# EV Bus 2027

Set MATLAB’s current folder to `Modeling` and run `run_EV_Bus_2027`. The script opens the model, simulates Stuttgart to Hamburg, checks the signals listed in Excel and plots the results.

- Edit the vehicle parameters in `EV_Bus_2027_Model_Info.xlsx` and save the workbook before running. The model reads both parameter sheets at initialization.
- The default drive cycle is `Route/Stuttgart_Hamburg.mat`. Select another drive in [EVBusSimulation](../Simulation/EVBusSimulation.m). See the [route catalogue](Route/README.md) for data sources and assumptions.
- Inspect `sMP` and `logout` in the MATLAB workspace after the run. The default logging interval is 0.1 seconds.
- `EV_Bus_2027_example.mat` contains a saved reference run. The simulation script leaves this file unchanged.

Simulink can recreate `slprj/` and `*.slxc` during normal use. Git ignores these cache files.

## Battery logging

In the Signals sheet, list the existing field first and separate additional names with commas, for example `logout.HVB_AvgCellTemp, logout.eess_average_Temperature`. Both the model and the simulation launcher copy the same samples to each name. Use plain field names for aliases.

`logout.HVB_Pwr_Cval` is terminal power in kW, positive for charging and negative for discharge. Both `logout.eess_wasteHeat_power` and `logout.eess_BatHW_P_SysLossPwr` report total battery Joule losses in kW. The existing `logout.HVB_PackLoss_W` reports losses for one pack in watts.
