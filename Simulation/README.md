# EV Bus simulation

Open `EVBusSimulation.m` in MATLAB and click **Run**. The launcher finds the sibling `Modeling` folder automatically.

1. Select a **Route** at the top. Stuttgart to Hamburg is the default. The [route catalogue](../Modeling/Route/README.md) describes the ten additional drives. Reopen the launcher after adding route files.
2. Choose a subsystem tab. Use the dropdown within a tab to switch between settings, curves and maps. Double-click a value and press Enter to commit it. **Preview** toggles the plot to give the table more room.
3. Select a cell to see its parameter name and original value below the grid. **Reset parameter** restores that whole parameter, including every page of a selected map. **Reset tab** and **Reset all** restore larger groups. Reopen the launcher to pick up changes saved in Excel.
4. Click **Run and save**. Wait for the saved filename, distance and final SOC to appear at the bottom.

Each completed run creates a separate `EV_Bus_2027_<route>_yyyyMMdd_HHmmss_SSS.mat` file beside the script. Load it with MATLAB's `load` command to inspect `logout`, `sMP.routeFile` and `sMP.route`. The workbook stays unchanged.

## Editing maps

The bold top row and first column are editable breakpoints. For example, the BMS maps have battery temperature down the left and SOC across the top. The interior cells contain current limits for one pack.

Motor and inverter losses use shared speed, torque and voltage breakpoints. Choose a voltage page in the toolbar and edit the top-left cell to change its voltage. Motor speed also applies to the torque limits. Changes to these axes affect every linked view.

An asterisk on a tab indicates edits. Modified map cells appear in bold italics. The edit count tracks changed parameters, including entire arrays. To change table dimensions, update the corresponding axes and matrices together in Excel. Calculated controller limits are read-only.
