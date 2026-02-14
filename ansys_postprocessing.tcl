#!/usr/bin/env wish
# =============================================================================
# ANSYS Post-Processing Utility for Altair Hyperview 2023+
# =============================================================================
#
# Description:
#   This script provides an automated post-processing workflow for ANSYS
#   Mechanical analysis results in Altair Hyperview. It creates a Tk-based
#   GUI for selecting input files, then configures a 6-window layout with
#   specific result plots applied to each window.
#
# Input Files:
#   File 1 - ANSYS Database (.cdb)       : Finite element model definition
#   File 2 - ANSYS Results (.rst)         : Structural analysis results
#   File 3 - LCF Life Results (.hwascii)  : Low-cycle fatigue life data
#   File 4 - Temperature Input (.hwascii) : Thermal loading data
#   File 5 - Legend File (.tcl)           : Hyperview legend configuration
#
# Window Layout (6 windows, layout ID 11 = 2 rows x 3 columns):
#   +-------------------+-------------------+-------------------+
#   | Window 1          | Window 2          | Window 3          |
#   | Model: .cdb       | Model: .cdb       | Model: .cdb       |
#   | Result: Temp      | Result: LCF Life  | Result: .rst      |
#   | (.hwascii)        | (.hwascii)        | Displacement      |
#   +-------------------+-------------------+-------------------+
#   | Window 4          | Window 5          | Window 6          |
#   | Model: .cdb       | Model: .cdb       | Model: .cdb       |
#   | Result: .rst      | Result: .rst      | Result: .rst      |
#   | vonMises Stress   | P1 Stress         | P3 Stress         |
#   +-------------------+-------------------+-------------------+
#
# Usage:
#   Run within Hyperview via: File > Run > Tcl/Tk Script
#   Or from the Tcl console: source /path/to/ansys_postprocessing.tcl
#
# Compatibility:
#   Altair Hyperview 2023 and later versions
#
# Author: ANSYS Post-Processing Automation
# =============================================================================

# =============================================================================
# GLOBAL VARIABLES
# =============================================================================
# File path variables - populated by the GUI file selection dialogs
set ::cdb_file ""       ;# Path to ANSYS database (.cdb) model file
set ::rst_file ""       ;# Path to ANSYS results (.rst) file
set ::lcf_file ""       ;# Path to LCF life results (.hwascii) file
set ::temp_file ""      ;# Path to temperature input (.hwascii) file
set ::legend_file ""    ;# Path to Hyperview legend configuration (.tcl) file

# =============================================================================
# PROCEDURE: browse_file
# =============================================================================
# Opens a native file browser dialog for the user to select a specific file
# type, and updates both the global variable and the associated GUI entry
# widget with the selected path.
#
# Arguments:
#   var_name   - Name of the global variable to store the file path
#   file_types - List of file type filters for the dialog (Tk format)
#   entry_w    - Tk entry widget path to display the selected file path
#
# Returns:
#   None (updates global variable and entry widget as side effects)
# =============================================================================
proc browse_file {var_name file_types entry_w} {
    set filename [tk_getOpenFile \
        -title "Select File" \
        -filetypes $file_types]

    if {$filename ne ""} {
        set ::$var_name $filename
        # Clear the entry widget and insert the new file path
        $entry_w delete 0 end
        $entry_w insert 0 $filename
    }
}

# =============================================================================
# PROCEDURE: validate_files
# =============================================================================
# Checks that all 5 required input files have been selected before proceeding.
# Displays an error dialog if any files are missing.
#
# Returns:
#   1 if all files are selected, 0 otherwise
# =============================================================================
proc validate_files {} {
    set missing_files {}

    if {$::cdb_file eq ""} {
        lappend missing_files "ANSYS Database (.cdb)"
    }
    if {$::rst_file eq ""} {
        lappend missing_files "ANSYS Results (.rst)"
    }
    if {$::lcf_file eq ""} {
        lappend missing_files "LCF Life Results (.hwascii)"
    }
    if {$::temp_file eq ""} {
        lappend missing_files "Temperature Input (.hwascii)"
    }
    if {$::legend_file eq ""} {
        lappend missing_files "Legend File (.tcl)"
    }

    if {[llength $missing_files] > 0} {
        set msg "The following files have not been selected:\n\n"
        foreach f $missing_files {
            append msg "  - $f\n"
        }
        append msg "\nPlease select all required files before proceeding."
        tk_messageBox -icon error -title "Missing Files" -message $msg
        return 0
    }

    return 1
}

# =============================================================================
# PROCEDURE: setup_window
# =============================================================================
# Configures a single Hyperview window by loading a model file and result
# file, then optionally applying a contour plot with the specified data type
# and component.
#
# This procedure handles the complete handle chain required by the Hyperview
# TCL API:
#   session -> project -> page -> window -> client -> model -> result -> contour
#
# Arguments:
#   page_handle   - Handle to the active Hyperview page
#   window_index  - 1-based index of the window to configure
#   model_file    - Path to the model file (.cdb)
#   result_file   - Path to the result file (.rst, .hwascii)
#   data_type     - Result data type for contour plot (e.g., "Displacement",
#                   "Stress"). Pass "" to skip contour configuration.
#   data_comp     - Result data component (e.g., "mag", "vonMises", "P1", "P3").
#                   Only used when data_type is not empty.
#   legend_tcl    - Path to the legend .tcl file to source for this window
#
# Returns:
#   None
#
# Notes:
#   - The window client type is set to "Animation" (Hyperview post-processing)
#   - All handles are properly released after use to prevent memory leaks
#   - The legend .tcl file is sourced after contour application to ensure
#     the legend formatting is applied correctly
# =============================================================================
proc setup_window {page_handle window_index model_file result_file data_type data_comp legend_tcl} {
    # --- Activate and obtain the target window ---
    $page_handle SetActiveWindow $window_index
    $page_handle GetWindowHandle win_h $window_index

    # Set the window client to Animation mode (required for post-processing)
    win_h SetClientType "Animation"

    # --- Obtain the post-processing client handle ---
    win_h GetClientHandle post_h

    # --- Load the model file into this window ---
    # AddModel loads the FE model definition (.cdb provides mesh, elements,
    # materials, boundary conditions etc.)
    post_h AddModel $model_file

    # --- Load the result file ---
    # GetActiveModel returns the ID of the currently active model
    # AddResult associates a result file with that model
    set active_model_id [post_h GetActiveModel]
    post_h GetModelHandle model_h $active_model_id
    model_h AddResult $result_file

    # --- Apply contour plot if data type is specified ---
    if {$data_type ne ""} {
        # Obtain the result control handle from the model
        model_h GetResultCtrlHandle result_h

        # Obtain the contour control handle from the result controller
        result_h GetContourCtrlHandle contour_h

        # Enable contour display on this window
        contour_h SetEnableState true

        # Enable contour rendering in the display options
        post_h SetDisplayOptions "contour" true

        # Set the result data type (e.g., "Displacement", "Stress")
        # Note: SetDataType always returns success even with invalid names.
        # Invalid data types will cause the contour to display as solid gray.
        contour_h SetDataType $data_type

        # Set the data component based on the result type
        # For displacement: "mag" = magnitude (resultant)
        # For stress: "vonMises", "P1" (max principal), "P3" (min principal)
        if {$data_type eq "Displacement"} {
            # Displacement results use vector components
            contour_h SetDataComponent $data_comp
        } else {
            # Stress results may use shell layers; set to "max" for
            # conservative envelope across top/mid/bottom shell layers
            contour_h SetShellLayer "max"

            # Enable shell and solid element dimension for stress extraction
            contour_h SetDimensionEnabled shell true
            contour_h SetDimensionEnabled solid true

            # Set the stress component (vonMises, P1, P3, etc.)
            contour_h SetDataComponent shell $data_comp
            contour_h SetDataComponent solid $data_comp
        }

        # Enable the legend display for this window
        post_h SetDisplayOptions "legend" true

        # Release contour and result handles
        contour_h ReleaseHandle
        result_h ReleaseHandle
    } else {
        # Even without a contour, enable the legend for the hwascii results
        # which may have their own contour data embedded
        post_h SetDisplayOptions "legend" true
    }

    # --- Apply the custom legend configuration ---
    # The legend .tcl file (exported from Hyperview's Edit Legend dialog)
    # contains formatting commands that configure the legend appearance
    # (colors, number of levels, min/max, title, etc.)
    if {$legend_tcl ne ""} {
        source $legend_tcl
    }

    # --- Release all handles for this window (reverse order) ---
    model_h ReleaseHandle
    post_h ReleaseHandle
    win_h ReleaseHandle
}

# =============================================================================
# PROCEDURE: run_postprocessing
# =============================================================================
# Main execution procedure that orchestrates the entire post-processing
# workflow. Called when the user clicks "Run Post-Processing" in the GUI.
#
# Workflow:
#   1. Validates that all 5 input files have been selected
#   2. Destroys the GUI window
#   3. Opens the Hyperview handle stack
#   4. Obtains session, project, and page handles
#   5. Sets the page layout to 6 windows (2 rows x 3 columns)
#   6. Configures each of the 6 windows with appropriate model/result/contour
#   7. Releases all handles and closes the stack
#
# Window configuration summary:
#   Win 1: Model(.cdb) + Temperature(.hwascii)  - no contour (native data)
#   Win 2: Model(.cdb) + LCF Life(.hwascii)     - no contour (native data)
#   Win 3: Model(.cdb) + Results(.rst)           - Displacement magnitude
#   Win 4: Model(.cdb) + Results(.rst)           - von Mises stress
#   Win 5: Model(.cdb) + Results(.rst)           - P1 (max principal) stress
#   Win 6: Model(.cdb) + Results(.rst)           - P3 (min principal) stress
#
# Returns:
#   None
# =============================================================================
proc run_postprocessing {} {
    # --- Step 1: Validate all files are selected ---
    if {![validate_files]} {
        return
    }

    # Store file paths in local variables for clarity
    set cdb    $::cdb_file
    set rst    $::rst_file
    set lcf    $::lcf_file
    set temp   $::temp_file
    set legend $::legend_file

    # --- Step 2: Close the GUI ---
    # Destroy the file selection dialog since we no longer need it
    destroy .file_selector

    # --- Step 3: Open the Hyperview handle stack ---
    # hwi OpenStack creates a new scope for handle management.
    # All handles obtained between OpenStack/CloseStack are automatically
    # tracked for proper cleanup.
    hwi OpenStack

    # --- Step 4: Obtain session, project, and page handles ---
    # The handle hierarchy in Hyperview is:
    #   hwi -> session -> project -> page -> window -> client -> model
    hwi GetSessionHandle session_h

    session_h GetProjectHandle project_h

    # Get the currently active page (Hyperview can have multiple pages)
    set active_page [project_h GetActivePage]
    project_h GetPageHandle page_h $active_page

    # --- Step 5: Set page layout to 6 windows ---
    # Layout ID 11 = 2 rows x 3 columns (6 total windows)
    # See Altair documentation hwIPage SetLayout for all layout type IDs:
    #   0=1win, 1=2H, 2=2V, 9=4win, 10=6(3x2), 11=6(2x3),
    #   12=9win, 15=16win, etc.
    page_h SetLayout 11

    # --- Step 6: Configure each window ---
    # Provide user feedback via console
    puts "============================================"
    puts "ANSYS Post-Processing Utility"
    puts "============================================"
    puts "Setting up 6-window layout..."
    puts ""

    # ----- Window 1: Temperature Distribution -----
    # Model: ANSYS .cdb database
    # Results: Temperature input (.hwascii)
    # Contour: Native hwascii data (no explicit contour type set)
    puts "Window 1: Loading temperature distribution..."
    setup_window page_h 1 $cdb $temp "" "" $legend

    # ----- Window 2: LCF Life Results -----
    # Model: ANSYS .cdb database
    # Results: Low-cycle fatigue life (.hwascii)
    # Contour: Native hwascii data (no explicit contour type set)
    puts "Window 2: Loading LCF life results..."
    setup_window page_h 2 $cdb $lcf "" "" $legend

    # ----- Window 3: Displacement Magnitude -----
    # Model: ANSYS .cdb database
    # Results: ANSYS .rst structural results
    # Contour: Displacement, magnitude component
    puts "Window 3: Loading displacement results..."
    setup_window page_h 3 $cdb $rst "Displacement" "mag" $legend

    # ----- Window 4: von Mises Stress -----
    # Model: ANSYS .cdb database
    # Results: ANSYS .rst structural results
    # Contour: Stress, von Mises equivalent stress
    # (Combines all stress components into a single scalar for yield assessment)
    puts "Window 4: Loading von Mises stress..."
    setup_window page_h 4 $cdb $rst "Stress" "vonMises" $legend

    # ----- Window 5: Maximum Principal Stress (P1) -----
    # Model: ANSYS .cdb database
    # Results: ANSYS .rst structural results
    # Contour: Stress, P1 (maximum principal stress)
    # (Largest eigenvalue of the stress tensor - important for brittle fracture)
    puts "Window 5: Loading P1 (max principal) stress..."
    setup_window page_h 5 $cdb $rst "Stress" "P1" $legend

    # ----- Window 6: Minimum Principal Stress (P3) -----
    # Model: ANSYS .cdb database
    # Results: ANSYS .rst structural results
    # Contour: Stress, P3 (minimum principal stress)
    # (Smallest eigenvalue of the stress tensor - most compressive stress)
    puts "Window 6: Loading P3 (min principal) stress..."
    setup_window page_h 6 $cdb $rst "Stress" "P3" $legend

    # --- Step 7: Release handles and close the stack ---
    page_h ReleaseHandle
    project_h ReleaseHandle
    session_h ReleaseHandle

    hwi CloseStack

    puts ""
    puts "============================================"
    puts "Post-processing setup complete."
    puts "============================================"
    puts ""
    puts "Window Summary:"
    puts "  1: Temperature distribution"
    puts "  2: LCF fatigue life"
    puts "  3: Displacement magnitude"
    puts "  4: von Mises stress"
    puts "  5: P1 (max principal) stress"
    puts "  6: P3 (min principal) stress"
    puts ""
    puts "Legend file applied to all windows."
    puts "============================================"
}

# =============================================================================
# GUI CONSTRUCTION
# =============================================================================
# Build the Tk-based file selection dialog. The GUI provides:
#   - 5 file input rows, each with a label, text entry, and Browse button
#   - File type filters appropriate to each input file
#   - A "Run Post-Processing" button that triggers the automation
#   - A "Cancel" button to abort without making changes
# =============================================================================

# --- Create the main GUI window ---
toplevel .file_selector
wm title .file_selector "ANSYS Post-Processing Utility - File Selection"
wm resizable .file_selector 0 0

# Center the window on screen with a reasonable size
wm geometry .file_selector 700x400

# --- Header frame with title and description ---
frame .file_selector.header -padx 10 -pady 10
pack .file_selector.header -fill x

label .file_selector.header.title \
    -text "ANSYS Post-Processing Setup" \
    -font {Helvetica 14 bold}
pack .file_selector.header.title -anchor w

label .file_selector.header.desc \
    -text "Select all required input files, then click 'Run Post-Processing' to\nconfigure the 6-window layout with results." \
    -justify left
pack .file_selector.header.desc -anchor w -pady {5 0}

# --- Separator ---
frame .file_selector.sep -height 2 -bd 1 -relief sunken
pack .file_selector.sep -fill x -padx 10

# --- File selection frame ---
frame .file_selector.files -padx 10 -pady 10
pack .file_selector.files -fill both -expand true

# Define file type filters for each input file category
# Each filter list contains: {description extension} pairs
set cdb_types   {{"ANSYS Database" {.cdb}} {"All Files" {*}}}
set rst_types   {{"ANSYS Results" {.rst .rth .rmg}} {"All Files" {*}}}
set hw_types    {{"HW ASCII Results" {.hwascii}} {"All Files" {*}}}
set tcl_types   {{"TCL Legend File" {.tcl}} {"All Files" {*}}}

# --- Helper procedure: create a file selection row ---
# Creates a labeled row with entry field and browse button
# Arguments:
#   parent     - Parent frame widget path
#   row        - Grid row number
#   label_text - Display label for the file input
#   var_name   - Global variable name to store selected path
#   file_types - Tk file type filter list
proc create_file_row {parent row label_text var_name file_types} {
    # File number label (left column)
    label ${parent}.lbl${row} -text $label_text -anchor w -width 30
    grid ${parent}.lbl${row} -row $row -column 0 -sticky w -padx {0 5} -pady 3

    # Text entry showing selected file path (middle column)
    entry ${parent}.ent${row} -width 40
    grid ${parent}.ent${row} -row $row -column 1 -sticky ew -padx {0 5} -pady 3

    # Browse button (right column)
    button ${parent}.btn${row} \
        -text "Browse..." \
        -command [list browse_file $var_name $file_types ${parent}.ent${row}]
    grid ${parent}.btn${row} -row $row -column 2 -padx {0 0} -pady 3
}

# Allow the entry column to expand with window resizing
grid columnconfigure .file_selector.files 1 -weight 1

# --- Create the 5 file selection rows ---
# Row 0: ANSYS Database (.cdb) - the FE model mesh and element definitions
create_file_row .file_selector.files 0 \
    "1. ANSYS Database (.cdb):" \
    cdb_file $cdb_types

# Row 1: ANSYS Results (.rst) - structural analysis results (displacements,
#         stresses, strains, reaction forces, etc.)
create_file_row .file_selector.files 1 \
    "2. ANSYS Results (.rst):" \
    rst_file $rst_types

# Row 2: LCF Life Results (.hwascii) - low-cycle fatigue life calculated
#         by a fatigue solver, stored in Hyperview ASCII format
create_file_row .file_selector.files 2 \
    "3. LCF Life Results (.hwascii):" \
    lcf_file $hw_types

# Row 3: Temperature Input (.hwascii) - thermal loading or temperature
#         distribution data in Hyperview ASCII format
create_file_row .file_selector.files 3 \
    "4. Temperature Input (.hwascii):" \
    temp_file $hw_types

# Row 4: Legend File (.tcl) - exported from Hyperview's Edit Legend dialog,
#         defines color scale, min/max, number of levels, and formatting
create_file_row .file_selector.files 4 \
    "5. Legend File (.tcl):" \
    legend_file $tcl_types

# --- Button frame ---
frame .file_selector.buttons -padx 10 -pady 10
pack .file_selector.buttons -fill x

# "Run Post-Processing" button - triggers the main automation workflow
button .file_selector.buttons.run \
    -text "Run Post-Processing" \
    -command run_postprocessing \
    -width 20 \
    -bg "#4a7a4a" \
    -fg "white"
pack .file_selector.buttons.run -side right -padx {5 0}

# "Cancel" button - closes the GUI without making any changes
button .file_selector.buttons.cancel \
    -text "Cancel" \
    -command {destroy .file_selector} \
    -width 10
pack .file_selector.buttons.cancel -side right

# --- Status bar ---
label .file_selector.status \
    -text "Select all 5 input files, then click 'Run Post-Processing'." \
    -anchor w -relief sunken -padx 5
pack .file_selector.status -fill x -side bottom

# =============================================================================
# Keep the GUI event loop running (only needed when run as standalone script;
# when sourced inside Hyperview, the main event loop is already active)
# =============================================================================
# Note: Uncomment the following line if running outside Hyperview for testing:
# tkwait window .file_selector
