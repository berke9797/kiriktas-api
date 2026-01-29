# -*- coding: utf-8 -*-
"""
Asset Classifier for Turkish VUK Amortization Audit Tool.

Uses fuzzy string matching to classify assets based on:
1. Keyword-to-class mappings (MAP sheet)
2. Direct class name matching (VUK_LISTE sheet)
3. Confidence scoring with threshold-based filtering

Never guesses in ambiguous cases - marks as "İNCELE" instead.
"""

import re
from pathlib import Path
from typing import Dict, List, Optional, Tuple, NamedTuple
from dataclasses import dataclass

import pandas as pd
from rapidfuzz import fuzz, process

from .config import (
    CONFIDENCE_THRESHOLD,
    MIN_FUZZY_SCORE,
)


class ClassificationError(Exception):
    """Raised when classification rules cannot be loaded."""
    pass


@dataclass
class VUKClass:
    """Represents a VUK asset class with its rules."""
    asset_class: str
    useful_life_years: int
    normal_rate: float


@dataclass
class KeywordMapping:
    """Represents a keyword to asset class mapping."""
    keyword: str
    asset_class: str
    priority: int


@dataclass
class ClassificationResult:
    """Result of classifying a single asset."""
    asset_class: Optional[str]
    useful_life_years: Optional[int]
    normal_rate: Optional[float]
    confidence_score: float
    explanation: str
    needs_review: bool


class AssetClassifier:
    """
    Classifies assets based on VUK rules using fuzzy string matching.

    Loads rules from rules_amortisman.xlsx:
    - VUK_LISTE sheet: asset_class, useful_life_years, normal_rate
    - MAP sheet: keyword, asset_class, priority
    """

    def __init__(self, rules_path: str | Path):
        """
        Initialize classifier with VUK rules.

        Args:
            rules_path: Path to rules_amortisman.xlsx

        Raises:
            ClassificationError: If rules file is invalid
        """
        self.rules_path = Path(rules_path)
        self.vuk_classes: Dict[str, VUKClass] = {}
        self.keyword_mappings: List[KeywordMapping] = []

        self._load_rules()

    def _load_rules(self) -> None:
        """Load VUK rules from Excel file."""
        if not self.rules_path.exists():
            raise ClassificationError(
                f"Kurallar dosyasi bulunamadi: {self.rules_path}"
            )

        try:
            # Load VUK_LISTE sheet
            df_vuk = pd.read_excel(
                self.rules_path,
                sheet_name='VUK_LISTE',
                engine='openpyxl'
            )

            required_cols = ['asset_class', 'useful_life_years', 'normal_rate']
            missing = [c for c in required_cols if c not in df_vuk.columns]
            if missing:
                raise ClassificationError(
                    f"VUK_LISTE sayfasinda eksik sutunlar: {missing}"
                )

            for _, row in df_vuk.iterrows():
                asset_class = str(row['asset_class']).strip()
                if asset_class and asset_class != 'nan':
                    self.vuk_classes[asset_class.lower()] = VUKClass(
                        asset_class=asset_class,
                        useful_life_years=int(row['useful_life_years']),
                        normal_rate=float(row['normal_rate'])
                    )

            # Load MAP sheet
            df_map = pd.read_excel(
                self.rules_path,
                sheet_name='MAP',
                engine='openpyxl'
            )

            required_cols = ['keyword', 'asset_class', 'priority']
            missing = [c for c in required_cols if c not in df_map.columns]
            if missing:
                raise ClassificationError(
                    f"MAP sayfasinda eksik sutunlar: {missing}"
                )

            for _, row in df_map.iterrows():
                keyword = str(row['keyword']).strip()
                asset_class = str(row['asset_class']).strip()
                if keyword and keyword != 'nan' and asset_class and asset_class != 'nan':
                    self.keyword_mappings.append(KeywordMapping(
                        keyword=keyword.lower(),
                        asset_class=asset_class,
                        priority=int(row['priority']) if pd.notna(row['priority']) else 0
                    ))

            # Sort mappings by priority (higher first)
            self.keyword_mappings.sort(key=lambda x: x.priority, reverse=True)

            if not self.vuk_classes:
                raise ClassificationError("VUK_LISTE bos veya gecersiz")

            if not self.keyword_mappings:
                raise ClassificationError("MAP bos veya gecersiz")

        except Exception as e:
            if isinstance(e, ClassificationError):
                raise
            raise ClassificationError(f"Kurallar yuklenirken hata: {e}")

    def _normalize_description(self, description: str) -> str:
        """Normalize asset description for matching."""
        desc = description.lower().strip()
        # Remove extra whitespace
        desc = re.sub(r'\s+', ' ', desc)
        return desc

    def _find_keyword_matches(
        self,
        description: str
    ) -> List[Tuple[KeywordMapping, float]]:
        """
        Find keyword matches for a description.

        Returns list of (mapping, score) tuples sorted by score * priority.
        """
        desc_normalized = self._normalize_description(description)
        matches = []

        for mapping in self.keyword_mappings:
            keyword = mapping.keyword

            # Exact substring match (highest confidence)
            if keyword in desc_normalized:
                score = 100.0
                matches.append((mapping, score))
                continue

            # Fuzzy match using token set ratio (handles word order)
            score = fuzz.token_set_ratio(keyword, desc_normalized)

            # Also try partial ratio for substring-like matching
            partial_score = fuzz.partial_ratio(keyword, desc_normalized)

            # Use the better score
            best_score = max(score, partial_score)

            if best_score >= MIN_FUZZY_SCORE:
                matches.append((mapping, best_score))

        # Sort by combined score (confidence * priority factor)
        def sort_key(item):
            mapping, score = item
            # Priority adds up to 10% bonus
            priority_bonus = min(mapping.priority / 100, 0.1)
            return score * (1 + priority_bonus)

        matches.sort(key=sort_key, reverse=True)

        return matches

    def _find_direct_class_match(
        self,
        description: str
    ) -> Optional[Tuple[str, float]]:
        """
        Try to match description directly to VUK class names.

        Returns (class_name, score) or None.
        """
        desc_normalized = self._normalize_description(description)

        # Get all class names
        class_names = list(self.vuk_classes.keys())

        if not class_names:
            return None

        # Use process.extractOne for efficient matching
        result = process.extractOne(
            desc_normalized,
            class_names,
            scorer=fuzz.token_set_ratio
        )

        if result and result[1] >= MIN_FUZZY_SCORE:
            return (self.vuk_classes[result[0]].asset_class, result[1])

        return None

    def classify(self, description: str) -> ClassificationResult:
        """
        Classify an asset based on its description.

        Args:
            description: Asset description text

        Returns:
            ClassificationResult with matched class and confidence
        """
        if not description or not description.strip():
            return ClassificationResult(
                asset_class=None,
                useful_life_years=None,
                normal_rate=None,
                confidence_score=0.0,
                explanation="Bos aciklama - siniflandirma yapilamaz",
                needs_review=True
            )

        # Try keyword matching first (preferred method)
        keyword_matches = self._find_keyword_matches(description)

        if keyword_matches:
            best_match, score = keyword_matches[0]

            # Check for ambiguity - if top 2 matches are close but different classes
            if len(keyword_matches) >= 2:
                second_match, second_score = keyword_matches[1]
                if (second_match.asset_class.lower() != best_match.asset_class.lower()
                    and second_score >= score * 0.9):
                    # Ambiguous - two different classes with similar scores
                    return ClassificationResult(
                        asset_class=None,
                        useful_life_years=None,
                        normal_rate=None,
                        confidence_score=score,
                        explanation=(
                            f"Belirsizlik: '{best_match.keyword}' -> "
                            f"{best_match.asset_class} (%{score:.0f}) vs "
                            f"'{second_match.keyword}' -> "
                            f"{second_match.asset_class} (%{second_score:.0f})"
                        ),
                        needs_review=True
                    )

            # Get VUK class details
            class_key = best_match.asset_class.lower()
            if class_key in self.vuk_classes:
                vuk_class = self.vuk_classes[class_key]

                # Determine if needs review based on confidence
                needs_review = score < CONFIDENCE_THRESHOLD

                return ClassificationResult(
                    asset_class=vuk_class.asset_class,
                    useful_life_years=vuk_class.useful_life_years,
                    normal_rate=vuk_class.normal_rate,
                    confidence_score=score,
                    explanation=(
                        f"Anahtar kelime eslesmesi: '{best_match.keyword}' -> "
                        f"{vuk_class.asset_class} (oncelik: {best_match.priority})"
                    ),
                    needs_review=needs_review
                )
            else:
                # Keyword maps to unknown class
                return ClassificationResult(
                    asset_class=best_match.asset_class,
                    useful_life_years=None,
                    normal_rate=None,
                    confidence_score=score * 0.5,  # Reduce confidence
                    explanation=(
                        f"Anahtar kelime '{best_match.keyword}' eslesti ancak "
                        f"'{best_match.asset_class}' sinifi VUK_LISTE'de yok"
                    ),
                    needs_review=True
                )

        # Try direct class name matching as fallback
        direct_match = self._find_direct_class_match(description)

        if direct_match:
            class_name, score = direct_match
            class_key = class_name.lower()

            if class_key in self.vuk_classes:
                vuk_class = self.vuk_classes[class_key]
                needs_review = score < CONFIDENCE_THRESHOLD

                return ClassificationResult(
                    asset_class=vuk_class.asset_class,
                    useful_life_years=vuk_class.useful_life_years,
                    normal_rate=vuk_class.normal_rate,
                    confidence_score=score,
                    explanation=(
                        f"Dogrudan sinif adi eslesmesi: {vuk_class.asset_class}"
                    ),
                    needs_review=needs_review
                )

        # No match found
        return ClassificationResult(
            asset_class=None,
            useful_life_years=None,
            normal_rate=None,
            confidence_score=0.0,
            explanation=(
                f"Eslesme bulunamadi - aciklama: '{description[:50]}...'"
                if len(description) > 50 else
                f"Eslesme bulunamadi - aciklama: '{description}'"
            ),
            needs_review=True
        )

    def get_rules_summary(self) -> str:
        """Get a summary of loaded rules."""
        return (
            f"Yuklenen kurallar:\n"
            f"  - VUK siniflari: {len(self.vuk_classes)}\n"
            f"  - Anahtar kelime eslesmesi: {len(self.keyword_mappings)}"
        )
