# CCTV Planner — iOS Field App

Native iPhone app for field technicians. Uses PDFKit for plan rendering (no Safari memory issues).

## Setup in Xcode

1. Open Xcode → **File → New → Project**
2. Select **iOS → App**
3. Configure:
   - **Product Name:** CCTVPlanner
   - **Bundle Identifier:** com.cctvplanner.fieldapp
   - **Interface:** SwiftUI
   - **Language:** Swift
   - **Minimum Deployment:** iOS 17.0
4. Delete the auto-generated `ContentView.swift`
5. Drag all files from `CCTVPlanner/` folder into the Xcode project:
   - `CCTVPlannerApp.swift`
   - `Models/` folder
   - `Services/` folder
   - `Views/` folder
   - `Info.plist`
6. Build and run on iPhone or Simulator

## Backend Connection

- **Debug (Simulator):** Connects to `http://localhost:8080`
- **Release (Device):** Connects to `https://cctv-planner-491120.uc.r.appspot.com`

To test on a real device against your local backend, update the `baseURL` in `APIClient.swift` to your Mac's local IP (e.g., `http://192.168.1.x:8080`).

## Architecture

```
CCTVPlannerApp (entry point)
├── ContentView (router: store list vs plan view)
├── StoreListView (list of published stores)
├── PlanView (PDFKit + marker overlay — the main view)
└── DeviceDetailSheet (toggle progress per device)

StoreManager (central state manager)
└── APIClient (REST calls to backend)
```

## Key Features

- **PDFKit rendering** — native iOS PDF engine, unlimited zoom, ~10-30 MB memory
- **Marker overlay** — device positions shown as colored circles on the plan
- **Progress tracking** — 3 steps per device (cable, installed, switch)
- **Real-time sync** — progress changes sent to backend immediately
- **Pull-to-refresh** — store list updates on pull down
