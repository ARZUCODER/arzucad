# ArzuCAD 📐🤖

> An AI draftsman for AutoCAD — describe a drawing in plain language and ArzuCAD plans it, draws it in a built-in viewer, exports DXF, and pushes it straight to AutoCAD.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini-Vertex_AI-8E75B2?logo=googlegemini&logoColor=white)
![AutoCAD](https://img.shields.io/badge/AutoCAD-DXF_%2B_SCR-E51050?logo=autodesk&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-macOS_·_Windows-000000?logo=apple&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)

ArzuCAD applies the agentic architecture of [arzu_code](https://github.com/arzucoder/arzu_code) to **technical drawing** instead of writing code. The agent reasons about your request and calls drafting tools — `draw_line`, `draw_wall`, `draw_door`, `add_dimension`, `set_layer` and more — to build a real plan, then bridges it to AutoCAD through Autodesk's own platform-neutral formats (DXF + `.scr`). No plugin required.

## ✨ Features
- 🤖 **Agent loop** — the AI plans, then calls drafting tools step by step
- 🧠 **Two engines** — Vertex AI (Gemini) or Arzu Cloud (self-hosted backend)
- 🖼️ **Vision** — attach a reference drawing and the agent reproduces/continues it
- 🔎 **Web search** — verifies standards, dimensions, and symbols
- 🟢 **Built-in 2D viewer** — see the drawing render live, no AutoCAD needed
- 📐 **DXF export + live `.scr` bridge** — opens in AutoCAD on macOS & Windows

## 🛠️ Tech Stack
- **Language:** Dart
- **Framework:** Flutter (macOS & Windows desktop)
- **State:** Riverpod
- **AI:** firebase_ai (Gemini via Vertex AI) + a pluggable cloud engine
- **Export:** custom DXF writer, AutoCAD `.scr`/`.lsp` bridge, PDF
- **UI:** Google Fonts, Lucide icons, desktop_drop, file_picker

## 📁 Project Structure
```
lib/
├── models/
├── providers/        # Riverpod state
├── services/
│   ├── agent_service.dart      # the drafting agent loop
│   ├── cad_tools.dart          # draw_line / draw_wall / add_dimension …
│   ├── cad_executor.dart       # runs tool calls onto the canvas
│   ├── dxf_exporter.dart       # DXF writer
│   ├── autocad_bridge.dart     # .scr / .lsp live bridge
│   ├── pdf_exporter.dart
│   └── arzu_cloud_service.dart # alternate cloud engine
├── ui/               # home, settings, history, viewer widgets
├── theme/
└── main.dart
```

## 🚀 Getting Started
```bash
flutter pub get
flutter run -d macos          # or: flutter run -d windows
```

On first run, open **Settings (⚙️)** and pick an engine:
- **Vertex AI** — via your own Firebase project (needs internet).
- **Arzu Cloud** — enter your backend URL + access key.

Then just ask, for example:
> Draw a 3×4 m bedroom plan — with walls, a door, a window, and dimensions.

## 🔌 AutoCAD Bridge
ArzuCAD talks to AutoCAD two ways, both plugin-free and cross-platform:
- **DXF** — write `arzucad.dxf` and open it in any AutoCAD or free viewer.
- **Live `.scr`** — write `.dxf` + `.scr` + `.lsp` to a sync folder and replay the drawing onto your current AutoCAD document with one command.

See [AUTOCAD_SETUP.md](AUTOCAD_SETUP.md) for the full setup.

## 🗺️ Roadmap
The same agent architecture extends to **Revit, 3ds Max, and Blender** — each with its own `*_tools.dart` + executor + exporter.

---

<div align="center">

**Powered by [ARZUCODER](https://arzucoder.uz)** ⚡

</div>
