import { createRoot } from "react-dom/client";
import { App } from "./app/App";
import "./styles/style.css";
import "./styles/mobile.css";

createRoot(document.getElementById("root")!).render(<App />);
