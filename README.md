# ANSYS Post-Processing Utility for Altair Hyperview

A TCL/Tk script that automates ANSYS Mechanical post-processing in Altair Hyperview 2023+. It provides a GUI for file selection and configures a 6-window layout with temperature, fatigue life, displacement, and stress contour plots.

## Requirements

- Altair Hyperview 2023 or later
- ANSYS Mechanical analysis output files

## Input Files

| # | File Type | Format | Description |
|---|-----------|--------|-------------|
| 1 | ANSYS Database | `.cdb` | Finite element model (mesh, elements, materials) |
| 2 | ANSYS Results | `.rst` | Structural analysis results |
| 3 | LCF Life Results | `.hwascii` | Low-cycle fatigue life data |
| 4 | Temperature Input | `.hwascii` | Thermal loading / temperature distribution |
| 5 | Legend File | `.tcl` | Hyperview legend configuration (exported from Edit Legend) |

## Window Layout

The script creates a 2x3 grid (6 windows) on the active page:

```
+---------------------+---------------------+---------------------+
| Win 1: Temperature  | Win 2: LCF Life     | Win 3: Displacement |
| Model: .cdb         | Model: .cdb         | Model: .cdb         |
| Result: .hwascii    | Result: .hwascii    | Result: .rst        |
+---------------------+---------------------+---------------------+
| Win 4: vonMises     | Win 5: P1 Stress    | Win 6: P3 Stress    |
| Model: .cdb         | Model: .cdb         | Model: .cdb         |
| Result: .rst        | Result: .rst        | Result: .rst        |
+---------------------+---------------------+---------------------+
```

## Usage

### Running Inside Hyperview

**Option A — File Menu:**
1. Open Altair Hyperview
2. Go to `File > Run > Tcl/Tk Script...`
3. Navigate to and select `ansys_postprocessing.tcl`
4. The file selection GUI will appear

**Option B — Tcl Console:**
1. Open the Tcl Console in Hyperview (`View > Command Window`)
2. Run:
   ```tcl
   source /path/to/ansys_postprocessing.tcl
   ```

### Running in Batch Mode

```bash
hw -clientconfig hwpost.dat -tcl ansys_postprocessing.tcl
```

### Workflow

1. The GUI opens with 5 file selection rows
2. Click "Browse..." for each file and select the appropriate input
3. Click "Run Post-Processing"
4. The script validates that all files are selected, then:
   - Sets the page layout to 6 windows
   - Loads the model and results into each window
   - Applies contour plots for windows 3–6
   - Sources the legend `.tcl` file in every window

## Legend File

The legend `.tcl` file controls contour color scales, min/max values, and formatting. To create one:

1. In Hyperview, configure a contour legend to your preference
2. Right-click the legend > `Edit Legend`
3. Click `Save...` and save as a `.tcl` file

## API Reference

Key Hyperview TCL API calls used:

| Command | Purpose |
|---------|---------|
| `hwi OpenStack` / `CloseStack` | Handle scope management |
| `hwi GetSessionHandle` | Session access |
| `page SetLayout 11` | Set 2x3 window grid (layout ID 11) |
| `post AddModel` | Load FE model file |
| `model AddResult` | Load result file into model |
| `contour SetDataType` | Set result type (Displacement, Stress) |
| `contour SetDataComponent` | Set component (mag, vonMises, P1, P3) |
| `contour SetEnableState` | Enable contour rendering |

## Troubleshooting

- **Gray contour plot**: The data type or component name does not match what is available in the results file. Verify the ANSYS `.rst` file contains the expected result types.
- **Legend not applied**: Ensure the `.tcl` legend file was exported from Hyperview's Edit Legend dialog and is compatible with your Hyperview version.
- **File not loading**: Confirm file paths contain no special characters. Use forward slashes `/` in paths even on Windows.
