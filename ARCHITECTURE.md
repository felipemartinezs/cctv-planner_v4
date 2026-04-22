# CCTV Planner v4 — Arquitectura Técnica del MVP Híbrido

## Visión General

```
┌─────────────────────────────────────────────────────────────┐
│                    Google Cloud Platform                      │
│  ┌───────────────────────────────────────────────────────┐  │
│  │              App Engine (Node.js)                      │  │
│  │  ┌─────────────────┐  ┌────────────────────────────┐  │  │
│  │  │ Project Library  │  │  Operational Progress      │  │  │
│  │  │ API              │  │  API                       │  │  │
│  │  └────────┬────────┘  └─────────────┬──────────────┘  │  │
│  │           │                          │                 │  │
│  │  ┌────────┴──────────────────────────┴──────────────┐  │  │
│  │  │              Preprocesamiento                     │  │  │
│  │  │  PDF → markers, records, segmentation, preview    │  │  │
│  │  └──────────────────────┬───────────────────────────┘  │  │
│  └─────────────────────────┼─────────────────────────────┘  │
│                            │                                 │
│  ┌─────────────┐  ┌───────┴───────┐  ┌──────────────────┐  │
│  │  Datastore   │  │ Cloud Storage  │  │  (Futuro)        │  │
│  │  - Projects  │  │ - PDFs         │  │  AI Operations   │  │
│  │  - Progress  │  │ - Previews     │  │  Advisor         │  │
│  │  - Audit     │  │ - Snapshots    │  │                  │  │
│  └─────────────┘  └───────────────┘  └──────────────────┘  │
└─────────────────────────────────────────────────────────────┘
         │                                    │
         │ REST API                           │ REST API
         ▼                                    ▼
┌─────────────────┐                ┌─────────────────────────┐
│  Portal Web      │                │  App iPhone (Nativa)    │
│  (Gerencia)      │                │  (Técnico de Campo)     │
│                  │                │                         │
│  - Subir PDF     │                │  - Lista de tiendas     │
│  - Publicar      │                │  - Plano con PDFKit     │
│  - Ver avance    │                │  - Marcar avances       │
│  - Monitorear    │                │  - Sync offline         │
│                  │                │  - (Futuro) AI advisor  │
└─────────────────┘                └─────────────────────────┘
```

---

## 1. Entidades de Datos

### 1.1 PublishedProject (ya existe en v3 — se extiende)

```
Datastore Kind: "PublishedProject"
Key: scope (string, e.g. "4567-san-leandro-ca")

Campos existentes (v3):
  scope           string    Identificador único del proyecto
  title           string    "4567 - San Leandro"
  storeCode       string    "4567"
  city            string    "San Leandro"
  region          string    "CA"
  sourcePdfName   string    "4567 San Leandro.pdf"
  pdfAvailable    boolean   true cuando el PDF está en Cloud Storage
  pdfSizeBytes    number    tamaño del PDF original
  pdfBucket       string    bucket de Cloud Storage
  pdfObjectPath   string    "published-projects/{scope}/{filename}"
  pdfStorageMode  string    "cloud-storage"
  createdAt       number    timestamp ms
  updatedAt       number    timestamp ms

Campos NUEVOS para v4:
  preprocessed    boolean   true cuando el snapshot operativo está listo
  snapshotVersion number    versión del snapshot (para invalidación)
  markerCount     number    cantidad de markers extraídos del PDF
  deviceCount     number    cantidad de devices parseados
  segmentCount    number    cantidad de segmentos
  previewAvailable boolean  true cuando la preview JPEG está en Storage
```

### 1.2 OperationalProject (ya existe en v3 — sin cambios)

```
Datastore Kind: "OperationalProject"
Key: scope (string)

Campos:
  scope           string
  title           string
  sourcePdfName   string
  markerCount     number
  deviceCount     number
  createdAt       number
  updatedAt       number
```

### 1.3 OperationalDeviceProgress (ya existe en v3 — se extiende)

```
Datastore Kind: "OperationalDeviceProgress"
Key: deviceKey (string), Ancestor: OperationalProject/scope

Campos existentes (v3):
  cableRun         boolean
  installed        boolean
  switchConnected  boolean
  updatedAt        number    timestamp ms

Campos NUEVOS para v4:
  updatedBy        string    identificador del técnico (futuro)
```

### 1.4 ProjectSnapshot (NUEVO — artefacto preprocesado)

```
Cloud Storage: "published-projects/{scope}/snapshot.json"

Contenido:
{
  version: number,
  scope: string,
  plan: {
    width: number,          // dimensiones del PDF page 1
    height: number,
    pageCount: number,
    title: string
  },
  markers: [                // extraídos del PDF
    { id: number, x: number, y: number, label: string }
  ],
  records: [                // devices parseados y normalizados
    {
      key: string,
      id: number | null,
      name: string,
      partNumber: string,
      switchName: string,
      switchFamily: string,
      segmentLabel: string,   // pre-calculado por segmentación
      x: number | null,
      y: number | null,
      category: string,
      cables: number,
      iconDevice: string
    }
  ],
  segmentation: {
    labels: string[],
    grid: number[],         // Uint16Array serializado
    gridWidth: number,
    gridHeight: number,
    segments: [
      {
        label: string,
        deviceCount: number,
        centroidX: number,
        centroidY: number
      }
    ]
  }
}
```

### 1.5 PreviewImage (NUEVO — imagen del plano)

```
Cloud Storage: "published-projects/{scope}/preview.jpg"

JPEG del plano renderizado a resolución adecuada.
Se usa SOLO como thumbnail en la lista de tiendas.
La app iOS usa PDFKit con el PDF real para el plano interactivo.
```

---

## 2. Endpoints API

### 2.1 Existentes (v3 — sin cambios)

| Método | Ruta | Descripción |
|--------|------|-------------|
| `GET` | `/api/project-library` | Lista proyectos publicados |
| `POST` | `/api/project-library` | Crear/actualizar proyecto |
| `GET` | `/api/project-library/{scope}` | Obtener metadatos del proyecto |
| `PUT` | `/api/project-library/{scope}/file` | Subir PDF del proyecto |
| `GET` | `/api/project-library/{scope}/file` | Descargar PDF del proyecto |
| `GET` | `/api/operational-projects` | Lista proyectos operacionales |
| `GET` | `/api/operational-projects/{scope}` | Obtener proyecto + progreso completo |
| `PUT` | `/api/operational-projects/{scope}` | Sincronizar snapshot de progreso |
| `PUT` | `/api/operational-projects/{scope}/devices/{key}` | Actualizar progreso de un device |

### 2.2 Nuevos para v4

| Método | Ruta | Descripción |
|--------|------|-------------|
| `PUT` | `/api/project-library/{scope}/snapshot` | Guardar snapshot preprocesado (web lo envía) |
| `GET` | `/api/project-library/{scope}/snapshot` | Descargar snapshot operativo (JSON) |
| `GET` | `/api/operational-projects/{scope}/summary` | Resumen consolidado para app iOS |

### 2.3 Futuro (AI Operations Advisor)

| Método | Ruta | Descripción |
|--------|------|-------------|
| `POST` | `/api/operations-advisor/{scope}/daily-plan` | Generar propuesta de jornada |

---

## 3. Flujos

### 3.1 Publicar Proyecto (Gerencia → Backend)

```
Gerencia (web):
  1. Sube PDF via PUT /api/project-library/{scope}/file
  2. Backend almacena en Cloud Storage
  3. Gerencia llama POST /api/project-library/{scope}/preprocess
  4. Backend:
     a. Descarga PDF de Cloud Storage
     b. Parsea page 1: extrae markers, dimensiones
     c. Parsea tablas de datos: extrae device records
     d. Calcula segmentación (Voronoi grid)
     e. Genera preview JPEG
     f. Guarda snapshot.json en Cloud Storage
     g. Guarda preview.jpg en Cloud Storage
     h. Actualiza PublishedProject: preprocessed=true
  5. El proyecto queda disponible para técnicos
```

### 3.2 Abrir Tienda (Técnico → App iOS)

```
App iPhone:
  1. GET /api/project-library → lista de tiendas disponibles
  2. Técnico toca una tienda
  3. GET /api/project-library/{scope}/snapshot → descarga JSON (~50-200 KB)
  4. GET /api/project-library/{scope}/file → descarga PDF (~2-6 MB)
  5. GET /api/operational-projects/{scope} → descarga progreso actual
  6. App abre PDF con PDFKit nativo (zoom ilimitado, ~10-30 MB)
  7. App superpone markers y progreso sobre el plano
  8. Técnico ve exactamente qué está hecho y qué falta
```

### 3.3 Marcar Avance (Técnico → Sync)

```
App iPhone:
  1. Técnico toca un device → marca "cable instalado"
  2. App guarda localmente: { deviceKey, progress, timestamp }
  3. Cola de sync verifica conectividad
  4. Si hay red:
     PUT /api/operational-projects/{scope}/devices/{deviceKey}
     Body: { progress: { cableRun: true, installed: false, switchConnected: false } }
  5. Si NO hay red:
     Cambio queda en cola local (Core Data)
     Se sincroniza cuando hay red
  6. Backend actualiza Datastore
  7. Gerencia ve el cambio en su portal web (siguiente refresh)
```

### 3.4 Rotación de Técnico (Nuevo día, nueva tienda)

```
App iPhone:
  1. Técnico abre app → ve lista de tiendas
  2. Cada tienda muestra: título, % avance, última actualización
  3. Técnico toca "Martinez" (donde otro técnico trabajó ayer)
  4. App descarga snapshot + progreso actualizado
  5. Técnico ve todo el avance acumulado de todos los técnicos
  6. Sabe exactamente qué zonas/devices están pendientes
  7. Empieza a trabajar y marcar avances
```

---

## 4. Estructura del Proyecto v4

```
cctv-planner_v4/
├── ARCHITECTURE.md          ← este documento
├── backend/
│   ├── server.mjs           ← server principal (de v3)
│   ├── operational-progress-server.mjs  (de v3)
│   ├── project-library-server.mjs       (de v3, extendido)
│   ├── preprocess-plan.mjs  ← NUEVO: preprocesar PDF en servidor
│   ├── package.json
│   └── app.yaml
├── web/                     ← portal gerencia (futuro, migrar de v3)
│   └── (pendiente)
└── ios/                     ← app nativa iPhone
    └── CCTVPlanner/
        ├── CCTVPlanner.xcodeproj
        ├── Models/
        │   ├── Store.swift
        │   ├── DeviceRecord.swift
        │   ├── DeviceProgress.swift
        │   └── ProjectSnapshot.swift
        ├── Services/
        │   ├── APIClient.swift
        │   ├── SyncManager.swift
        │   └── OfflineStore.swift
        ├── Views/
        │   ├── StoreListView.swift
        │   ├── PlanView.swift         ← PDFKit + overlay
        │   ├── DeviceMarkerView.swift
        │   └── ProgressDashboard.swift
        └── Resources/
```

---

## 5. Stack Tecnológico

| Componente | Tecnología | Justificación |
|-----------|------------|---------------|
| Backend | Node.js 24 + App Engine | Ya existe y funciona |
| Base de datos | Datastore | Ya existe con datos reales |
| Storage | Cloud Storage | Ya existe con PDFs reales |
| App iOS | SwiftUI + PDFKit | PDFKit renderiza PDFs nativamente con zoom ilimitado usando ~10-30 MB |
| Offline | Core Data | Almacenamiento local nativo de Apple para cola de sync |
| Portal web | React (v3 existente) | Ya funciona para gerencia en desktop |

---

## 6. Qué se Reutiliza de v3

| Artefacto | Archivo en v3 | Se reutiliza como |
|-----------|--------------|-------------------|
| Server HTTP | `server.mjs` | `backend/server.mjs` |
| API progreso | `operational-progress-server.mjs` | `backend/operational-progress-server.mjs` |
| API librería | `project-library-server.mjs` | `backend/project-library-server.mjs` (extendido) |
| Config deploy | `app.yaml` | `backend/app.yaml` |
| Tipos de datos | `src/types.ts` | Referencia para modelos Swift |
| Parsing PDF | `src/lib/pdf.ts` | Referencia para `preprocess-plan.mjs` |
| Segmentación | `src/modules/plan-segmentation/` | Portar lógica a `preprocess-plan.mjs` |
| Parsing records | `src/lib/pdf-data-records.ts` | Portar lógica a `preprocess-plan.mjs` |

---

## 7. MVP Fase 1 — Alcance Mínimo

### Backend:
- [ ] Migrar server + APIs existentes a `backend/`
- [ ] Implementar `POST /preprocess` (PDF → snapshot JSON)
- [ ] Implementar `GET /snapshot` (devolver JSON preprocesado)
- [ ] Implementar `GET /summary` (resumen consolidado)

### App iOS:
- [ ] Lista de tiendas publicadas
- [ ] Descargar y abrir PDF con PDFKit (zoom nativo)
- [ ] Cargar snapshot y superponer markers/segments sobre el plano
- [ ] Marcar progreso por device (3 etapas: cable, installed, switch)
- [ ] Sincronizar progreso al backend
- [ ] Cola offline básica

### NO incluye en Fase 1:
- Rediseño visual avanzado
- AI Operations Advisor
- Analytics / dashboards complejos
- Multi-usuario con roles
- Historial de auditoría completo

---

## 8. Espacio para AI Operations Advisor (Futuro)

La arquitectura permite agregar un advisor que consume:
- `GET /api/operational-projects/{scope}` → progreso completo
- `GET /api/project-library/{scope}/snapshot` → contexto del proyecto
- Historial de cambios (cuando se agregue `updatedBy`)

Y expone:
- `POST /api/operations-advisor/{scope}/daily-plan`
  - Input: `{ technicianId?, focus?, constraints? }`
  - Output: `{ proposedTasks: [{ zone, devices, priority, reason }] }`

El endpoint conecta un LLM (Gemini/GPT) con el contexto operacional completo para generar la propuesta de jornada.
