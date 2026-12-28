# EV Bus 2027 engineering analysis

In MATLAB, open the Analysis folder and run `EVBusAnalysis`. The app lists the saved MAT files in the sibling Simulation folder. Select files with the Include checkboxes, choose the reference and press **Generate HTML report**. Use **Add MAT files** to browse elsewhere. Choosing the reference also selects it. Refresh rescans Simulation and resets the selection.

**Report sections** controls the optional chapters. Overview, data quality and methods are always visible. **Targets and assumptions** applies to this generation only. Enter numbers and press Enter before generating. Blank targets remain unclassified. The output folder defaults to Analysis/Results. The app opens the result in the default browser unless you clear the checkbox.

## Scripted generation

Run the following from Analysis. The first selected file is the comparison reference.

```matlab
[names,folder] = uigetfile('../Simulation/*.mat','Choose runs','MultiSelect','on');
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

- Use the run selector to switch the active vehicle. The comparison reference stays fixed. Only exact saved route-array matches get a power overlay. Compare configuration differences and initial conditions before attributing an effect.
- Drag across a time series to zoom and double-click to reset. Switch between elapsed time and distance. Event charts use the selected episode. The maps show calibration values, occupancy and energy by nearest operating cell.
- **KPI ↓** exports all selected valid simulations with units. Print / PDF prints the current view. Open any collapsed details you need first.
- The single HTML file works offline with JavaScript enabled. It contains settings, calibration data, route coordinates where available and reduced traces even if a section is hidden. Check disclosure requirements before sharing.
- Input files need the project's numeric logout structure and matching sMP snapshot. Use trusted MAT files. The reference must be valid. Excluded secondary files appear in Data quality. Missing required channels fail that run. The temperature aliases are interchangeable. Excel supplies optional descriptions and can differ from a historical run.
- Energy is at the battery terminals. Range assumes repeated duty and the configured SOC window. Zero passengers disables per-passenger reporting. The default 1% energy residual check is a diagnostic screen. No design acceptance targets are assumed. A simulated limit or coincidence alone cannot establish hardware performance or causality. Validate potential savings with matched reruns and measured maps.

## Maintenance

Tested with MATLAB R2025a and Edge. No Simulink run, extra MATLAB toolbox, report server or internet connection is needed. The generator reads inputs without modifying them. All numerical work uses the original timestamps. Trace reduction only affects the browser display.

- Config/analysis.json stores defaults. Config/methods.txt and Config/units.json supply the methods appendix and indicator units.
- private/evAnalyze.m calculates physical channels and indicators. evSummary.m splits signed power, evSegments.m finds episodes, evRoute.m checks geographic metadata and evDetail.m builds operating maps, diagnostic windows and sensitivity estimates.
- Templates contains HTML, CSS and JavaScript embedded at generation time. Regenerate after changing them.
- Run `runAnalysisTests` on the saved project simulations or `runAnalysisTests(fullfile(folder,cellstr(names)))` on selected completed runs. Tests include the configured physical closure screen and create a temporary report. See Tests/Validation.md for the original checks.
