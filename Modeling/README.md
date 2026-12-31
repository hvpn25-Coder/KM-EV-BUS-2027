# EV Bus 2027

See the [model architecture and signal tracing guide](Architecture.md) for the subsystem hierarchy, local signal tags and logging paths.

Set MATLAB’s current folder to `Modeling` and run `run_EV_Bus_2027`. The script opens the model, simulates Stuttgart to Hamburg, checks the signals listed in Excel and plots the results.

- Edit the vehicle parameters in `EV_Bus_2027_Model_Info.xlsx` and save the workbook before running. The model reads both parameter sheets at initialization.
- The default drive cycle is `Route/Stuttgart_Hamburg.mat`. Select another drive in [EVBusSimulation](../Simulation/EVBusSimulation.m). See the [route catalogue](Route/README.md) for data sources and assumptions.
- Inspect `sMP` and `logout` in the MATLAB workspace after the run. The default logging interval is 0.1 seconds.
- To generate a saved run for analysis, use **Run and save** in [EVBusSimulation](../Simulation/EVBusSimulation.m). The MAT file contains `sMP` and `logout` and is saved in `Simulation/Results/`.

Simulink can recreate `slprj/` and `*.slxc` during normal use. Git ignores these cache files.

The six **Vehicle Configuration Info** fields and `sMP.phys.mec.mec_axleConfig` are saved in `sMP` for reference only. They do not affect the simulation.

## Road loads

The model uses `sMP.phys.mec.aero.aeroCdA_m2` in m² to compute aerodynamic drag as `0.5 × rho × CdA × v²`. The logged force `logout.mec_veh_FiAirDrag_info` is in N.

Use the dimensionless coefficient `sMP.phys.mec.mec_fRollCoeffOverall` in the Mechanical tab. At speed v in m/s the total rolling force is `Crr × mass × g × cos(atan(gradePercent/100)) × min(1, v/rollV)`. The speed ramp avoids a finite opposing force at rest. The four logged wheel torques already share the total load. Sum them and divide once by wheel radius in metres to recover force in N.

The analysis integrates force times vehicle speed over seconds and divides by 3,600,000 to obtain wheel energy in kWh. The model run also integrates force over distance as a cross-check. The two estimates can differ slightly at finite logging intervals.

## Brake resistor

Set `brcPwrLim` in kW on Other Parameters or in the Brake resistor tab. Zero disables the resistor. The controller adds this rating to the available electrical braking power while retaining the motor limits. Generated DC power supplies auxiliaries first and charges the battery up to the BMS limit. The resistor absorbs the surplus up to its rating. Pneumatic brakes cover unmet wheel braking demand.

`logout.hvs_BRC_ACT_PowerCh1_kW` is positive dissipated power sampled every 0.1 s. Integrate it over seconds and divide by 3600 for heat in kWh. The rating is continuous with no thermal derating.

## Signal names and units

Grade resistance uses `logout.mec_veh_FiGradeRes_info` in newtons, positive uphill and negative downhill.

Mechanical logs use `logout.mec_veh_transVel` in m/s and `logout.mec_veh_transPos` in metres. The run summary converts these to km/h and km. Each `logout.pne_brk_Axle1_BrakingPower` through `logout.pne_brk_Axle4_BrakingPower` is positive dissipated power in kW. The sum equals total service brake force in N times speed in m/s divided by 1000.

In the Signals sheet, list the existing field first and separate plain logout names with commas. Column D can supply one common unit or one unit per name in the same order. The model and Simulation GUI both use evBusLog. Equal units retain equal samples. Motor speeds use RPM and the rotSpeed aliases use rad/s. Gearbox output speed is in rad/s.

The **Pack capacity** value in `sMP Parameters` sets both `sMP.ctrl.bms.BMS_EOL_LimCellCpAh` and `sMP.phys.eess.cell_capacity` in Ah per pack. The SOC calculation applies the parallel pack count and battery health once.

The **Drive cable resistance** in `sMP Parameters` defaults to an assumed 0.005 Ω for the combined drive supply and return paths. `logout.hvs_cables_WasteHeat_power` is the square of the summed inverter DC currents times this resistance, divided by 1000 for kW. It adds to traction demand and reduces energy returned during braking. The model assumes a common DC voltage and excludes auxiliary wiring. Set the resistance to zero for ideal cables.

Average cell temperature is logged in °C as `logout.HVB_AvgCellTemp`, `logout.eess_average_Temperature` and `logout.eess_T_CellAvg`. The three fields share one modeled temperature.

Battery current (A) and terminal power are positive during charge. The Signals sheet logs terminal power in kW for `HVB_Pwr_Cval` and W for `eess_BatHW_P_SysPwr`. Earlier logs used kW for both. Total battery heat is in kW for `eess_wasteHeat_power` and W for `eess_BatHW_P_SysLossPwr`. The latter used kW in logs predating the drive DC-link channels. `HVB_PackLoss_W` is for one pack.

The two installed motors split torque and power equally. Each motor logs signed DC power in W and DC input current in A, positive for driving. The em1 and em2 pwrLoss channels contain motor losses alone in kW. Inverter, gearbox and final drive losses remain separate. Reserved motor 3 and 4 power, speed and torque channels read zero.

Signals rows 26 and 27 map each motor's torque independently to `hvs_zfCetrax_em1_trq` and `hvs_zfCetrax_em2_trq` in Nm. Gearbox output speed uses `hvs_zfCetrax_gbxOut_rotSpeed` in rad/s and gearbox loss uses `hvs_zfCetrax_gbx_pwrLoss_info` in kW.

## Gearbox calibration

The sMP Parameters sheet stores gearbox losses as `cat(3,[gear 1],[gear 2],[gear 3])`. Each page has 18 rows of shared motor speed in rpm and 13 columns of combined signed input torque in Nm. The gear number vector specifies the page order. The Simulation GUI also exposes individual cells in Electric Drive under Gearbox power loss. GUI edits apply to that simulation only.

The original grid is a provisional engineering assumption. Its node loss in kW is absolute input kW multiplied by a fraction. Base fractions for gears 1, 2 and 3 are 0.025, 0.018 and 0.012 respectively. Add 0.004 × (rpm / 4000)² and 0.003 × |Nm| / 1300, plus 0.003 during regeneration. The model uses the saved table directly. Editing a breakpoint does not regenerate its loss values.

The lookup clips outside the axes and interpolates between speed and torque nodes within the selected gear. Require nonnegative losses, zero at zero speed or torque and increasing signed output power with input torque. Unloaded drag, oil temperature and shift transients are excluded. Replace the assumptions with measured data when available.

The model subtracts loss in watts divided by input angular speed from combined shaft torque before multiplying by the gear ratio. The protected denominator is at least 0.000001 rad/s. Signed input minus signed output power equals dissipation for both power directions. The CPC uses the maximum mapped regenerative loss fraction together with the axle braking bound to prevent excessive wheel braking. Friction braking supplies any remaining demand.

The logger also saves `hvs_zfCetrax_gbxIn_torque` (Nm), `hvs_zfCetrax_gbxIn_rotSpeed` (rad/s), `hvs_zfCetrax_gbxIn_power_kW` and `hvs_zfCetrax_gbxOut_power_kW` at the configured log interval.
