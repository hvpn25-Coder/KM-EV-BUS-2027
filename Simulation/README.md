# EV Bus simulation

Open `EVBusSimulation.m` in MATLAB and click **Run**. The launcher finds the sibling `Modeling` folder automatically.

1. Select a **Route** and choose **Time based** or **Distance based** beside it. Stuttgart to Hamburg in distance mode is the GUI default. The [route catalogue](../Modeling/Route/README.md) describes the ten additional drives. Reopen the launcher after adding route files.
2. **Cruise control** starts unchecked. Check it to allow the CPC to hold speed on flagged sections. **Reset all** disables it. Choose a subsystem tab. Use the dropdown within a tab to switch between settings, curves and maps. Double-click a value and press Enter to commit it. **Preview** toggles the plot to give the table more room.
3. Select a cell to see its parameter name and original value below the grid. **Reset parameter** restores that whole parameter, including every page of a selected map. **Reset tab** and **Reset all** restore larger groups. Reopen the launcher to pick up changes saved in Excel.
4. Click **Run and save**. Wait for the saved filename, distance and final SOC to appear at the bottom.

Each run creates `EV_Bus_2027_<route>_<mode>_yyyyMMdd_HHmmss_SSS.mat` in `Simulation/Results`. Inspect `sMP.routeMode` and `sMP.bdry.env.road` for the mode and original stations. The runtime `sMP.route` matrix holds the planned elapsed seconds, km/h, percent grade and °C.

**Time based** follows the schedule, including planned stop intervals, even when vehicle speed deviates from the target. **Distance based** looks up speed, grade and ambient temperature at the actual position. The displayed route duration is an estimate. The bus brakes at each stop, waits at standstill, then departs. After the final dwell the model allows one logging interval to capture completion. A timeout at twice the planned duration plus 300 seconds saves a partial run if the bus cannot finish.

The six road fields are sampled every 0.1 s by default. `logout.m_Way` is scheduled distance in time mode or actual position clipped to the route in distance mode. `logout.mec_veh_transPos` always gives actual position. `logout.s_StopTime` shows the assigned duration while dwelling and zero otherwise. `env_distanceMode` and `env_routeComplete` are binary flags. Both modes record `env_stopRequest` for braking and holding. Time mode applies the same brake override as distance mode two solver steps before each scheduled dwell and releases it at scheduled departure. Distance mode also records `env_stopIndex` (one-based next stop, including the destination).

## Editing maps

The bold top row and first column are editable breakpoints. For example, the BMS maps have battery temperature down the left and SOC across the top. The interior cells contain current limits for one pack.

Motor and inverter losses use shared speed, torque and voltage breakpoints. Choose a voltage page in the toolbar and edit the top-left cell to change its voltage. Motor speed also applies to the torque limits. Changes to these axes affect every linked view.

An asterisk on a tab indicates edits. Modified map cells appear in bold italics. The edit count tracks changed parameters, including entire arrays. To change table dimensions, update the corresponding axes and matrices together in Excel. Calculated controller limits are read-only.
