# European bus routes

Choose a drive in the Route selector in [EVBusSimulation](../../Simulation/EVBusSimulation.m). Stuttgart to Hamburg remains the original default. The ten additional scenarios below run offline.

| Route | Driving scenario | Departure UTC | km | min | Stops | Grade (%) | Air (°C) |
|---|---|---|---:|---:|---:|---:|---:|
| [Berlin City](Berlin_City.mat) | City centre | 2024-05-14 06:00 | 8.5 | 25.4 | 19 | -3.2 to 2.4 | 15.0 to 15.6 |
| [Copenhagen Suburban](Copenhagen_Suburban.mat) | Suburban feeder | 2024-11-12 15:00 | 20.3 | 41.5 | 15 | -1.9 to 1.6 | 5.4 to 5.8 |
| [Florence Siena](Florence_Siena.mat) | Interurban Tuscany | 2024-10-16 08:00 | 67.3 | 77.0 | 3 | -7.0 to 7.0 | 17.3 to 19.4 |
| [Galway to Clifden](Galway_to_Clifden.mat) | Rural Connemara | 2024-04-11 10:00 | 78.6 | 77.7 | 4 | -4.0 to 4.0 | 11.9 to 13.9 |
| [Innertkirchen Oberwald](Innertkirchen_Oberwald.mat) | Swiss Alps via Grimsel Pass | 2024-08-10 10:00 | 38.7 | 51.1 | 0 | -11.0 to 11.0 | 20.3 to 26.8 |
| [Lisbon Cascais](Lisbon_Cascais.mat) | Atlantic coast | 2024-07-24 14:00 | 26.6 | 39.2 | 8 | -4.2 to 4.2 | 24.5 to 36.7 |
| [Munich Ingolstadt](Munich_Ingolstadt.mat) | German Autobahn A9 | 2024-06-18 09:00 | 73.4 | 55.1 | 0 | -4.0 to 4.0 | 22.8 to 25.4 |
| [Paris Urban](Paris_Urban.mat) | Urban arterial | 2024-08-12 13:00 | 15.0 | 41.8 | 19 | -8.0 to 6.6 | 35.1 to 35.2 |
| [Reims Troyes](Reims_Troyes.mat) | French motorway A26 | 2024-09-09 11:00 | 124.2 | 95.0 | 0 | -3.9 to 2.7 | 18.4 to 19.6 |
| [Rovaniemi Sodankyla](Rovaniemi_Sodankyla.mat) | Arctic winter highway | 2024-01-04 08:00 | 129.3 | 106.5 | 0 | -3.3 to 6.0 | -22.1 to -20.6 |

## Using the data

Each MAT file contains only `sMP`. Its `sMP.bdry.env.road` structure has six fields.

| Field | Meaning |
|---|---|
| `m_Way` | Increasing scheduled distance in metres, starting at zero |
| `mps_SpeedRq` | Requested speed in m/s at each station |
| `s_StopTime` | Dwell in seconds at each station, zero where there is no dwell |
| `altitude_abs_startPos_m` | Scalar starting altitude in metres |
| `pct_Slope` | Signed road grade in percent, positive uphill |
| `sta_CCFlag` | 1 permits cruise when enabled, 0 requires driver control |

Each flag applies from its station up to the next one. Use contiguous ones to mark eligible sections. Cruise defaults to off. Enable it in the configurator or pass true as the fourth argument to `evBusInit`. The setting is saved in `sMP.ctrl.cpc.cruiseEnabled`. The CPC uses a separate PI controller with the same gains and continuous integral tracking for smooth handover. During cruise both pedals are zero. The normalized CPC requests are `logout.cpc_CCTractionReq` and `logout.cpc_CCBrakeReq`. The latter feeds both regenerative and pneumatic brake calculations. Set the flag to zero before decelerating for a stop, at the stop and at the final station. The model uses actual position in distance mode and the scheduled station times in time mode. It logs the active state as `logout.sta_CCFlag` and the set speed as `logout.drv_CCSetSpeed_kmh` (zero when inactive). Older routes without the field default to inactive.

Cruise sections are scenario assumptions. The three longest constant-speed stretches per selected motorway route were screened for speeds of at least 70 km/h and grades within ±3%. At least 250 m was left inactive at both ends of each stretch. Each retained section is at least 1 km long.

| Route | Active distance (km) | Active sections (km from start, rounded) |
|---|---:|---|
| Munich–Ingolstadt | 37.794 | 4.220–23.512, 34.304–43.074, 52.845–62.576 |
| Reims–Troyes | 80.735 | 8.741–29.872, 40.973–87.926, 88.576–101.227 |
| Stuttgart–Hamburg | 7.600 | 19.601–23.601, 25.601–27.501, 35.802–37.502 |

All eight other routes have the flag set to zero throughout.

Use equal-length double column vectors except for the scalar altitude. Set speed to zero at every stop. Include at least one moving station between stops. The elapsed travel time between stations is twice their distance difference divided by the sum of their speeds. The loader repeats each stop at departure to hold zero speed during timed replay.

Distance mode interpolates squared speed between stations and takes the square root, consistent with constant acceleration on each segment. Grade and ambient temperature interpolate linearly by actual position. At a stop, a 0.04 m approach tolerance initiates braking. The timer counts stationary solver steps, rounding dwell up to the next step. The brake stays applied during dwell. A 0.35 m/s minimum moving request lets the vehicle leave zero-speed waypoints. The stop request always overrides this minimum.

`../RouteSupport.mat` keeps the original weather, map coordinates, terrain, source URLs and timing references keyed by filename. New filenames without weather data use 20 °C with a warning. The original Stuttgart distance is reconstructed from its speed and time to preserve its schedule. The largest difference from the map stations is 1.3 m.

From the Modeling folder, inspect the mountain speed profile with

```matlab
trip = load(fullfile('Route','Innertkirchen_Oberwald.mat'));
road = trip.sMP.bdry.env.road;
plot(road.m_Way/1000,road.mps_SpeedRq)
xlabel('Distance (km)')
ylabel('Requested speed (m/s)')
```

## Sources and limitations

- Geometry and segment estimates come from [OSRM](https://project-osrm.org/docs/v5.24.0/api/) using [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. These are driving routes. Bus access, turning clearances and seasonal closures have not been verified. Speeds are modeled from segment durations, curvature, grade and acceleration limits. Stops and dwell times are synthetic. The stop count excludes the terminals.
- Elevation comes from [Mapzen Terrain Tiles on AWS](https://registry.opendata.aws/terrain-tiles/) with [terrain data credits](https://github.com/tilezen/joerd/blob/master/docs/attribution.md). Heights were sampled by bilinear interpolation at approximately 10 m intervals. The model smooths terrain along distance, bounds grade by scenario and preserves the smoothed net height change. Bridges, tunnels, embankments and mountain switchbacks can differ from the ground surface. These estimates are unsuitable for surveying.
- Temperature uses [Open-Meteo Historical Weather](https://open-meteo.com/en/docs/historical-weather-api) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Hourly 2 m air temperatures were interpolated across route locations and UTC time. They represent gridded historical weather, not on-board measurements. Battery initial temperature stays independently adjustable in the Battery tab.
European terrain credits include the EU-funded Copernicus EU-DEM layers. Global GMTED2010 and SRTM terrain data are courtesy of the U.S. Geological Survey.
