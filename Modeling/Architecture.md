# EV Bus 2027 model architecture

Open `EV_Bus_2027.slx` from the Modeling folder. The upper row takes the route through the driver and CPC to the electric drive, brakes and vehicle. The lower row handles the DC power balance, battery, current limits and auxiliary load. Blue identifies route, driver and vehicle functions, amber identifies propulsion, green identifies energy storage and supply, and salmon identifies braking. Grey destinations collect logged channels.

## Where to look

| Question | Diagram | Follow these functions |
|---|---|---|
| Which speed, grade and ambient temperature apply? | Environment | TimeProfile, DistanceControl, RoadConditions and CruiseSchedule |
| Why did the bus stop or depart? | Environment/DistanceControl | StopSchedule → ArrivalDetection → DwellTimer → DepartureLogic. SpeedRequest governs launch and hold. RouteTermination allows the last sample to be logged. |
| Why did a pedal move? | Driver | SpeedController → StopHold → PedalOutputs. Cruise activation forces both pedal outputs to zero. |
| What set the torque command? | CPC | CruiseController → DemandSelection → TorqueRequest. PowerBudget and TorqueLimits determine the limits applied in LimitCommand. |
| Why did the transmission shift? | ElectricDrive | LoadFilter → ShiftStrategy → GearRatio → ShaftSpeed. TorqueEnvelope feeds the motor limits back to the CPC. |
| Where is propulsion power lost? | ElectricDrive | TorqueSplit feeds GearboxLosses and ElectricalLosses. CableLosses adds combined cable heat to signed DC demand. |
| How is braking allocated? | PneumaticBrake | BrakeBlending subtracts regenerative wheel force from brake demand. FrictionPower calculates heat. WheelBrakeLog distributes the logged axle channels. |
| What changes vehicle speed and distance? | VehicleDynamics | FinalDrive and RoadLoads feed ForceBalance → VehicleSpeed → TravelDistance. |
| What limits charging and discharging? | BMS and Auxiliary | Per-pack limits use SOC and temperature. The auxiliary demand shares the discharge budget. |
| What happens to excess regeneration? | BrakeResistor | The power acceptance calculation accounts for the auxiliary load and available battery charging current. |
| How are SOC and temperature integrated? | Battery | BatteryCurrent feeds ChargeState. TerminalVoltage uses the previous pack current. ResistiveHeating and CellTemperature close the thermal loop. |

## Trace a signal

- Follow direct lines for the principal commands and power flow. For bracketed tags use Simulink's signal tracing or search for the tag in the current diagram. Each Goto and its From readers are local to one diagram.
- Tags beginning with `Log_` feed the grey recording blocks. For example, follow `Log_CableHeat_kW` from CableLosses to DriveLog in ElectricDrive. The channel mapping in [evBusLog.m](evBusLog.m) converts the recorded array into `logout.hvs_cables_WasteHeat_power`.
- The former top-level **Powertrain** block is now **CPC**. Its existing workspace array remains `evPowertrain`. Scripts with hard-coded internal paths should use the hierarchy above.
- Functional groups are virtual subsystems. They preserve the discrete states, rate settings, equations and logging order. The layout follows MAAB-style readability conventions. Formal guideline compliance has not been assessed.

## Regression checks

Run [checkEVBus](../checkEVBus.m) from the project root to exercise the route parser, model, workbook signal definitions and report generation. The layout refactor was also compared against pre-refactor logs on Munich–Ingolstadt with cruise enabled, Berlin City in time mode and Innertkirchen–Oberwald in distance mode.
