import { Link } from "react-router-dom";

export default function Navbar() {
  return (
    <nav className="bg-white shadow-md p-4 flex justify-between items-center">
      <h1 className="text-2xl font-bold text-blue-600">KiriktasAPI</h1>
      <div className="space-x-6 text-gray-800 font-medium">
        <Link to="/" className="hover:text-blue-500">Home</Link>
        <Link to="/login" className="hover:text-blue-500">Login</Link>
        <Link to="/register" className="hover:text-blue-500">Register</Link>
        <Link to="/dashboard" className="hover:text-blue-500">Dashboard</Link>
      </div>
    </nav>
  );
}



