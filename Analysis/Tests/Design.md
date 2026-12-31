# Analysis design

Use a standalone MATLAB UIFigure with a grid layout. File selection, reference, sections and thresholds feed the same generator used from scripts. Run calculations in the foreground with progress and a visible error message. Process one saved simulation at a time. Do not run Simulink or alter the inputs.

| Decision | Logged dependencies | Method | Qualification |
|---|---|---|---|
| Cost per km | Current, voltage, position | Integrate signed terminal power over actual time | Alias signals are checks only |
| Stored depletion | Terminal, pack heat | Add parallel pack heat | Electrical approximation |
| Range | OCV, SOC, temperature, pack Ah | Integrate discharge OCV between SOC limits | Fixed temperature and repeated duty |
| Energy distribution | Auxiliary, both motors, axle, brake, rolling, air, grade, speed | Integrate dissipations and signed grade work plus endpoint kinetic energy | Compare to terminal energy |
| Torque limitation | Demand, CPC limits, actual gear, motor limits and BMS headroom | Identify simultaneous request clipping and deficits | Investigate rather than infer controller fault |
| Recovery | Wheel, friction, DC, battery | Separate electrical conversion and terminal capture | Friction is an upper bound |
| Alternatives | Ratios, torque curves, voltage-dependent maps | Test equal wheel torque at adjacent ratios | Instantaneous screen only |
| Comparison | Saved parameters and route arrays | Exact differences and normalized results | Control confounders before attribution |

Build the data checks and integration functions first, then diagnostics, self-contained graphics, controls and validation. Check physical closure, single and multi-run rendering, invalid input and user actions.

## Run overview

Keep the existing UIFigure and foreground callbacks. Discover current and legacy runs through one helper. Use one full-resolution summary for the reference tab and report, including cable heat, pack capacity, temperature aliases and cruise operation. Validate with both route modes and a historical run.
