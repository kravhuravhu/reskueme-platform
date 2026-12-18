import { useState } from "react";
import CallCenter from "./pages/CallCenter";
import AdminDashboard from "./pages/AdminDashboard";

function App() {
  const [activePage, setActivePage] = useState<"admin" | "call-center">("admin");

  return (
    <>
      <div
        style={{
          display: "flex",
          gap: "10px",
          padding: "12px 20px",
          background: "#1b1f24",
        }}
      >
        <button
          onClick={() => setActivePage("admin")}
          style={{
            padding: "10px 18px",
            border: "none",
            borderRadius: "6px",
            background: activePage === "admin" ? "#7a1b24" : "#30353c",
            color: "#fff",
            cursor: "pointer",
            fontWeight: 600,
          }}
        >
          Admin Dashboard
        </button>

        <button
          onClick={() => setActivePage("call-center")}
          style={{
            padding: "10px 18px",
            border: "none",
            borderRadius: "6px",
            background: activePage === "call-center" ? "#7a1b24" : "#30353c",
            color: "#fff",
            cursor: "pointer",
            fontWeight: 600,
          }}
        >
          Call Centre
        </button>
      </div>

      {activePage === "admin" ? <AdminDashboard /> : <CallCenter />}
    </>
  );
}

export default App;
