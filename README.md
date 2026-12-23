# Virtuoso SKILL Scripts

Cadence Virtuoso SKILL scripts for analog and mixed-signal IC layout/design checks, by Rakshitha S Hiremath.

## Scripts

### check_local_body_connection.il

Scans the currently open schematic and lists every MOSFET whose body/bulk terminal is connected to a local net — i.e. a net other than a power or ground net. It also reports whether the body is tied to the source, tied to the drain, or on a separate local net.

**Usage**

1. Open the schematic in Virtuoso.
2. In the CIW, load the script:

   ```skill
   load("check_local_body_connection.il")
   ```

3. Run:

   ```skill
   checkLocalBodyConnections()
   ```

**Customisation**

- Add your PDK/design supply names to `powerGroundNets` in the script if they differ.
- Add your MOSFET cell-name patterns to `mosfetCellPatterns` if your PDK uses different cell names.

## Routing Length Measurement

`routing_length.il` measures routing length in the current layout cellview in Cadence Virtuoso.

- If routing shapes are selected, it measures only the selected shapes.
- If nothing is selected, it measures all routing in the cell.
- It reports total routing length in µm, length by net and by layer, and total via count with vias by type, in a dialog and in the CIW.

### How to run

1. Open the layout in Virtuoso.
2. In the CIW, load the script: `load("routing_length.il")`
3. Click **Routing Length → Measure Routing Length…**, then press **Run**. Or run `measureRoutingLength()` in the CIW.

Compatible with Virtuoso 6.1.5+.
