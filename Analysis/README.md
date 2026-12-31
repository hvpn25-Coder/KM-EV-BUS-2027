# EV Bus 2027 engineering analysis

In MATLAB, open the Analysis folder and run `EVBusAnalysis`. The app lists the saved MAT files in `Simulation/Results` and the original `Simulation` folder, newest first. Select files with the Include checkboxes, choose the reference and press **Generate HTML report**. Use **Add MAT files** to browse elsewhere. Choosing the reference also selects it. Refresh rescans Simulation and resets the selection.

**Report sections** controls the optional chapters. Overview, data quality and methods are always visible. The output folder defaults to Analysis/Results. The app opens the result in the default browser unless you clear the checkbox.

## Run overview

The GUI and HTML share a summary calculated from the full log. It shows energy and tracking, actual cruise distance, pedal input during cruise, combined drive cable heat, pack capacity, temperature, logging interval and energy closure. The report compares the two stored capacity fields when both exist. A missing cable channel is marked unavailable in the overview.

Signal review reads all three average cell temperature names from the workbook. Historical files may have only one or two of them. A legacy source is identified in the table. The analysis checks agreement between recorded channels.

Previous HTML reports are preserved in `Results/Archive`. Regenerate from a MAT file for the current calculations.

## Stop comparison

Choose a reference run and open **Stop comparison**. The HTML report shows the same rows under **Route and duty cycle**. The mode comes from the saved parameters. Files predating the selector used time mode. Planned stops use the saved road stations or the zero-speed intervals in a legacy schedule.

Actual position is measured when speed first falls to 0.5 km/h or below. Actual duration includes low-speed creep until the first faster sample or log end. **Still s** isolates standstill and **Travel m** shows how far the bus moved during the stop. The time resolution is the logging interval. Distance mode matches stops by controller index. Time mode matches by overlap with the planned stop interval.

## Engineering targets

In **Targets and assumptions**, choose **Open Excel targets**. Edit the yellow cells E7:E14 on the Targets sheet of Config/EngineeringTargets.xlsx. Keep keys, units and comparison rules intact. Type 60 for 60 percent. Clear a cell to leave the indicator unclassified. Save the workbook, click **Reload targets**, then regenerate the report. Existing HTML files retain their original settings.

Both the GUI and evBusReport read the workbook. GUI edits take priority for the current session until reload. For a script override set e.g. `c.targets.consumption = 105;` or `c.targets.capture = NaN;` to skip a check. The report identifies overrides. Margins use the unrounded values, with negative margins indicating a miss. A value equal to the target meets it.

## Scripted generation

Run the following from Analysis. The first selected file is the comparison reference.

```matlab
[names,folder] = uigetfile('../Simulation/Results/*.mat','Choose runs','MultiSelect','on');
if ~isequal(names,0)
    [file,runs] = evBusReport(fullfile(folder,cellstr(names)));
    web(file,'-browser')
    disp(runs{1}.k)
end
```

To set explicit assumptions or choose a shorter report, use the same selected files and a configuration structure.

```matlab
c = jsondecode(fileread('Config/analysis.json'));
c.passengers = 40;  % normalization only, does not change simulated mass
sections = {'Overview','Energy','Driver','Diagnostics','Comparison'};
file = evBusReport(fullfile(folder,cellstr(names)),fullfile(pwd,'Results'),c,sections);
```

Omit sections to include all chapters. Available optional IDs are Configuration, Route, Consumption, Energy, Battery, BMS, Drive, Gears, Dynamics, Driver, Performance, Braking, Auxiliary, Diagnostics, Sensitivity, Comparison and Actions.

## Reading the report

Select a reference file and open **Gearbox losses** to inspect its per-gear totals and saved calibration pages. Under **Gears & axle** in the HTML report, select the gear and switch between calibration, residence time and dissipated energy. Totals use the full logs. Map occupancy assigns each sample to its nearest calibration point. An older file without a map retains its original logged losses and has no calibration pages. Neither the GUI nor HTML substitutes today's calibration into a historical simulation.

Open **Signal review** in the GUI to inspect each subsystem of the reference file. Calculated rows apply Excel expressions to the saved signals and parameters. The HTML appendix provides selectable traces for the remaining systems outside the drive and battery chapters. The table shows each name, native unit, full-run minimum and maximum, and whether the value was recorded under a legacy name. The Battery and Motors & inverters chapters have selectable traces with the same units. The Gears & axle chapter separates gearbox loss from axle loss.

Current logs use `hvs_zfCetrax_gbxOut_rotSpeed` in rad/s and `hvs_zfCetrax_gbx_pwrLoss_info` in kW. Older names remain readable. Electrical power at the DC link is logged in W, motor loss in kW and inverter loss in W. Battery terminal power is positive when charging. `HVB_Pwr_Cval` is in kW and `eess_BatHW_P_SysPwr` is in W. Earlier runs with both signals in kW are identified using current times voltage. Total battery heat appears in kW and W, while older runs without DC-link channels used kW for both heat aliases. Energy sums count each physical flow once.

- Use the run selector to switch the active vehicle. The comparison reference stays fixed. Only exact saved route-array matches get a power overlay. Compare configuration differences and initial conditions before attributing an effect.
- Drag across a time series to zoom and double-click to reset. Switch between elapsed time and distance. Event charts use the selected episode. The maps show calibration values, occupancy and energy by nearest operating cell.
- **KPI ↓** exports all selected valid simulations with units. Print / PDF prints the current view. Open any collapsed details you need first.
- The single HTML file works offline with JavaScript enabled. It contains settings, calibration data, route coordinates where available and reduced traces even if a section is hidden. Check disclosure requirements before sharing.
- Input files need the project's numeric logout structure and matching sMP snapshot. Use trusted MAT files. The reference must be valid. Excluded secondary files appear in Data quality. Missing required channels fail that run. The temperature aliases are interchangeable. Excel supplies optional descriptions and can differ from a historical run.
- Energy is at the battery terminals. Range assumes repeated duty and the configured SOC window. Zero passengers disables per-passenger reporting. The default 1% energy residual check is a diagnostic screen. The eight mixed duty targets are provisional assumptions. Validate them for the route and vehicle before sign-off. A simulated limit or coincidence alone cannot establish hardware performance or causality. Validate potential savings with matched reruns and measured maps.

## Maintenance

Tested with MATLAB R2025a and Edge. No Simulink run, extra MATLAB toolbox, report server or internet connection is needed. The generator reads inputs without modifying them. All numerical work uses the original timestamps. Trace reduction only affects the browser display.

- Config/analysis.json stores diagnostic settings. Config/EngineeringTargets.xlsx stores target values. Config/methods.txt and Config/units.json supply the methods appendix and indicator units.
- private/evAnalyze.m calculates physical channels and indicators. evSummary.m splits signed power, evSegments.m finds episodes, evRoute.m checks geographic metadata and evDetail.m builds operating maps, diagnostic windows and sensitivity estimates.
- Templates contains HTML, CSS and JavaScript embedded at generation time. Regenerate after changing them.
- Run `runAnalysisTests` on the saved project simulations or `runAnalysisTests(fullfile(folder,cellstr(names)))` on selected completed runs. Tests include the configured physical closure screen and create a temporary report. See Tests/Validation.md for the original checks.

