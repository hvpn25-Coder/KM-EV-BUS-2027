# EV Bus 2027

Set MATLAB’s current folder to `Modeling` and run `run_EV_Bus_2027`. The script opens the model, simulates Stuttgart to Hamburg, checks the signals listed in Excel and plots the results.

- Edit the vehicle parameters in `EV_Bus_2027_Model_Info.xlsx` and save the workbook before running. The model reads both parameter sheets at initialization.
- The default drive cycle is `Route/Stuttgart_Hamburg.mat`. Select another drive in [EVBusSimulation](../Simulation/EVBusSimulation.m). See the [route catalogue](Route/README.md) for data sources and assumptions.
- Inspect `sMP` and `logout` in the MATLAB workspace after the run. The default logging interval is 0.1 seconds.
- `EV_Bus_2027_example.mat` contains a saved reference run. The simulation script leaves this file unchanged.

Simulink can recreate `slprj/` and `*.slxc` during normal use. Git ignores these cache files.

## Signal names and units

In the Signals sheet, list the existing field first and separate plain logout names with commas. Column D can supply one common unit or one unit per name in the same order. The model and Simulation GUI both use evBusLog. Equal units retain equal samples. Motor speeds use RPM and the rotSpeed aliases use rad/s. Gearbox output speed is in rad/s.

Battery current (A) and terminal power (kW) are positive during charge. Total battery heat is in kW for `eess_wasteHeat_power` and W for `eess_BatHW_P_SysLossPwr`. The latter used kW in logs predating the drive DC-link channels. `HVB_PackLoss_W` is for one pack.

The two installed motors split torque and power equally. Each motor logs signed DC power in W and DC input current in A, positive for driving. The em1 and em2 pwrLoss channels contain motor losses alone in kW. Inverter losses remain separate. The ideal gearbox reports zero loss, with final-drive losses measured separately. Reserved motor 3 and 4 power, speed and torque channels read zero.

Signals rows 26 and 27 both specify `hvs_zfCetrax_em1_trq`. The logger keeps one field for that shared name and additionally logs `hvs_zfCetrax_em2_trq` for motor 2. The shared name requires identical torque samples.
