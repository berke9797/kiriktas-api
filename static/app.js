let token = null;
function register() {
  fetch('/register', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email: document.getElementById('email').value,
      password: document.getElementById('password').value
    })
  }).then(r => r.json()).then(console.log);
}
function login() {
  fetch('/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email: document.getElementById('email').value,
      password: document.getElementById('password').value
    })
  }).then(r => r.json()).then(data => {
    token = data.token;
    document.getElementById('auth').style.display = 'none';
    document.getElementById('secure').style.display = 'block';
  });
}
function logout() {
  token = null;
  document.getElementById('auth').style.display = 'block';
  document.getElementById('secure').style.display = 'none';
}
