# Validation record

MATLAB R2025a, five project simulations, 28 December 2026. Reproduce the numerical checks by running `runAnalysisTests` from Analysis.

| Run | Actual km | Terminal kWh | Absolute residual / gross draw |
|---|---:|---:|---:|
| Stuttgart to Hamburg 163252 | 668.630 | 553.3219 | 0.00187% |
| Stuttgart to Hamburg 163953 | 668.631 | 545.7240 | 0.00262% |
| Berlin City | 8.482 | 8.5469 | 0.10849% |
| Florence to Siena | 67.289 | 72.0632 | 0.01339% |
| Innertkirchen to Oberwald | 38.609 | 80.3574 | 0.01075% |

- Independently summed voltage × signed current over raw intervals and checked position differences, gross minus returned energy, signed grade work, mode totals, aliases, DC balance and the default 1% energy screen.
- Tested constant charge, constant draw, nonuniform sample spacing, power crossing zero, event duration, duplicate timestamps, missing or malformed channels, NaN, conflicting and alternate temperature names, missing reference and missing secondary file.
- Called the MATLAB app's generation callback with Berlin selected. Also checked a reduced report with only the three mandatory sections, a consumption criterion of 95 and seven unclassified targets. After adding Excel defaults, verified eight active criteria, a temporary GUI override, reload, a saved change to 95 and a blank in a workbook copy. The five runs met 8, 8, 6, 7 and 5 targets respectively. The regression test rejects a capture target above 100%.
- In offline Edge exercised run switching, operating bins, voltage selection, event selection, distance axis, linked zoom and reset. The full report produced 20 sections and a CSV with 196 indicator rows plus header. Checked the 412 px viewport for page overflow and printed the default reference view to a 50-page test PDF. No empty text pages were found. The browser proof was temporary.
- This checks calculations and software behavior for the available model outputs. No physical vehicle tests or controlled alternative calibrations were performed.

