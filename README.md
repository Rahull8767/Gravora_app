# GRAVORA MODEL GENERATOR
### 3D Model → Laser-Cut Assembly Kit

**GRAVORA Model Generator** is a production-oriented desktop application designed to transform 3D models created in Blender (STL/OBJ) into precision **2D laser-cuttable interlocking wooden pieces**, automatically scaled and nested for a **150 mm × 150 mm** laser cutter working area.

```text
Blender Model (.stl/.obj)
         ↓
  Model Import & Validation
         ↓
  Model Size & Scaling (Proportions Lock)
         ↓
  Material & Kerf Calibration (Actual Measured Thickness)
         ↓
  Deep Geometric Analysis
         ↓
  Automatic Slice Planning & Orientation
         ↓
  2D Cross-Section Slicing
         ↓
  Precision Interlocking Joints & Lead-in Chamfers
         ↓
  Laser Manufacturability Validation
         ↓
  150 × 150 mm Sheet Nesting (0° / 90° Optimization)
         ↓
  Production Export (Hairline Red SVG, DXF, Printable Assembly Guide, .gravora)
```

---

## 1. Visual Identity & Brand Direction

Built in accordance with the **GRAVORA** design standard:
- **Warm Ivory (`#F7F3EB`)**: Background canvas and spacious workspace.
- **Walnut Brown (`#754416`)**: Primary brand wordmark, structural accents, and action states.
- **Charcoal (`#29241F`)**: High-contrast typography and precise technical readouts.
- **Muted Brass (`#B58A4A`)**: Highlights, calibration references, and secondary indicators.
- **Laser Red (`#D93829` / `#FF0000`)**: Standard 0.1mm vector hairline cutting layer.
- **Engrave Blue (`#0000FF`)**: Optional piece label score/engrave layer.

---

## 2. Technical Architecture

- **Frontend**: Flutter Desktop (Dart), desktop-first responsive UI targeting Windows.
- **Backend / Geometry Engine**: Python 3 (FastAPI, Trimesh, Shapely, NumPy, SciPy, svgwrite, ezdxf, networkx).
- **Communication**: Loosely coupled local REST API over `http://127.0.0.1:8765/api`, asynchronous generation job system with polling.

---

## 3. Mathematical Conventions

### Slot Width Formula
```text
effective_slot_width = actual_thickness + laser_kerf + joint_clearance
```
- **Nominal vs. Actual**: Standard 3mm plywood commonly measures 3.10 – 3.25 mm. The engine uses **measured actual thickness** to prevent loose or jammed assemblies.
- **Half-Lap Joint Construction**: Slices along the primary axis (X) have slots carved upwards from the bottom edge to the midpoint ($z_{start}$ to $z_{mid}$). Perpendicular cross slices (Y) have slots carved downwards from the top edge to the midpoint ($z_{end}$ to $z_{mid}$).
- **Lead-in Chamfers**: 0.5 mm 45° lead-in chamfers at the open slot mouth allow pieces to guide into each other smoothly during physical assembly.
- **Real-World Units**: SVGs declare real-world millimeters (`width="150.0mm" height="150.0mm" viewBox="0 0 150.0 150.0"`).

---

## 4. Verification Test: Low-Poly Lion (`sample_models/lion.stl`)

A standardized low-poly lion test model was synthesized and verified through the entire pipeline:
- **Target Height**: 100 mm (scaled proportionally to $60.8 \times 100.0 \times 87.7$ mm).
- **Slice Orientation**: Vertical X-Y Interlocking Grid.
- **Generated Pieces**: 21 interlocking pieces (`A01`–`A10`, `B01`–`B11`).
- **Sheets Packed**: 11 sheets of $150 \times 150$ mm bed size.
- **Manufacturing Validation**: 100% Valid geometry, 0 disconnected pieces.
- **Outputs Produced**: `GRAVORA_Model_Sheet_01.svg` ... `11.svg`, `GRAVORA_Assembly_Guide.html`.

---

## 5. Running the Application

### Option A: One-Click Startup (Windows)
Double click `run_app.bat` or run in terminal:
```powershell
.\run_app.bat
```

### Option B: Manual Execution
1. Start the Python Geometry Engine:
```powershell
python backend/main.py
```
*(Server listens on `http://127.0.0.1:8765`)*

2. Start the Flutter Desktop Client:
```powershell
cd flutter_app
flutter run -d windows
```

### Option C: Running Test Suites
- Backend computational geometry & API tests:
```powershell
python -m unittest discover -s backend/tests -p "test_*.py" -v
```
- Flutter widget & UI tests:
```powershell
cd flutter_app
flutter test
```

