Inspected: 2026-12-12T06:04:44.9251825+02:00

# B1 saved stage-curve inspection — runs 1 and 2

Scope: read-only inspection of six retained PNGs plus episodes.csv and learning.csv. No full-run artifact was edited, regenerated or overwritten. JS calculations use numerically typed CSV fields; NaN loss values remain unavailable values and are never treated as zero.

Inputs:
- Run 1: output/td3-dev-20261212-014624-317/{episodes.csv,learning.csv,plots/stage-1.png,plots/stage-2.png,plots/stage-3.png}.
- Run 2: output/td3-dev-20261212-043248-131/{episodes.csv,learning.csv,plots/stage-1.png,plots/stage-2.png,plots/stage-3.png}.
- Both retained source/scripts/td3/td3_train.m snapshots were inspected at function stagePlot. Each filters by Stage, plots StageStep versus Return and movmean(Return,[9 0]), then exports stage-N.png. Current source was not used as a substitute for historical source.

Result: PASS for visual consistency of all six saved RETURN plots with the CSVs. Comparison covers titles/run names, stage-step ranges, early troughs/outliers, mid-stage peaks and final trailing-ten means, at PNG resolution. Raster files do not retain numeric line objects; this is not a claim of pixel-by-pixel or machine-exact reverse extraction.

Coverage limit: the saved PNGs contain return and its trailing-ten-episode mean only. There are NO saved waypoint, minimum-error or learning-loss plots in either plots folder. Their trends below come from the CSVs, not from nonexistent plotted panels. No new plots were generated in this read-only assignment. Nyx/submission owner can use this evidence without treating missing curve types as present.

Axis caution: PNG y axes autoscale separately. For example run-1/run-2 stage-2 ranges are roughly [-26,-6]/[-10,-6.5], and stage-3 roughly [-15,-5]/[-9.5,-6.5]. Apparent jaggedness or curve height across files is not a numerical performance comparison.

First/last windows below contain 50 episodes per stage. Return last10 is exactly the plotted trailing-ten endpoint. Binned data later use (previous endpoint, endpoint] stage-step boundaries. Episode-level minimum error is the saved minimum active-waypoint error during each episode; changing stage/case geometry prevents treating all stages as one identical target.

## Per-stage observations

Run 1, stage 1: return initially worsens to -47.026034 at stage step 2687, then recovers near -8 with occasional positive waypoint spikes. The trailing-ten mean peaks at -1.903362 at 39255 and ends -6.104578: recovery followed by a noisy plateau, not a steady rise. There are 15 waypoints (1 in the first 50 episodes, 6 in the last 50, 1 in the last 10). Median minimum error improves from 0.042489483 m in the first 50 to 0.029203187 m in the last 50, with fluctuations. The PNG shows the early trough, later spikes and final mean at the corresponding stage-step positions.

Run 1, stage 2: returns mostly sit near -8. The isolated -25.187320 return at stage step 68000 creates the visible trailing-ten dip to -11.100491 at 68400; the mean recovers and ends -8.162483. Waypoints are zero throughout. First/last-50 median minimum errors are 0.061676150/0.059090379 m, with nonmonotonic 10k-step bins rather than sustained convergence. The PNG's large dip and near-flat remaining baseline match the CSV.

Run 1, stage 3: return remains a noisy plateau around -8 (first/last-50 means -8.136196/-8.110296), with occasional negative outliers; minimum -14.198640 at stage step 41600. All waypoints remain zero. Minimum-error median rises from 0.091951868 to 0.097511396 m between the first/last 50 episodes; overall median 0.096382338 m. No persistent minimum-error improvement is visible numerically. The PNG's outliers, plateau, 150k endpoint and final trailing-ten mean -8.000481 agree with the CSV.

Run 2, stage 1: return first falls to -57.530472 at stage step 4360, then improves markedly in the middle of the stage. The trailing-ten mean reaches +4.986180 at 40436. Mean return for stage steps 30k-40k/40k-50k is +2.970221/+1.604680, then drops to -6.247789 for 50k-60k; the final ten mean is -7.409586. Waypoints total 66; 42 occur in 30k-50k, only 3 in 50k-60k and none in the final ten episodes. Median minimum error is 0.015306732/0.015759322 m in the two middle bins, then worsens to 0.035337484 m in 50k-60k. First/last-50 medians 0.033209921/0.022654729 m alone conceal this tail regression. The PNG matches the deeper early trough, large positive mid-stage spikes and falling tail.

Run 2, stage 2: return stays near -8, within -9.944610 to -6.694968, with final trailing-ten mean -8.114912. First/last-50 return means -8.170766/-7.995562 show only a small shift, without any waypoint. Waypoints remain zero; minimum-error medians 0.062071371/0.058870819 m fluctuate with cases, overall 0.065813502 m. The PNG's narrow return range, oscillating moving mean and 90k endpoint match these values; it does not show a sustained improvement.

Run 2, stage 3: return stays near -8 (first/last-50 means -7.972637/-8.075076; final trailing-ten -8.030821). Waypoints remain zero. First/last-50 median minimum errors worsen from 0.093267095 to 0.098156863 m; overall median 0.095791308 m. The PNG's plateau, late negative dip around 127.6k, 150k endpoint and ending mean agree with the CSV. This does not show later-stage waypoint learning.

## Return / waypoint / minimum-error reconciliation

| Run | Stage | Episodes | First50 mean return | Last50 mean return | Last10 mean return | Total WP | First50 WP | Last50 WP | First50 median min m | Last50 median min m | Stage median min m |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 164 | -24.038186 | -6.460583 | -6.104578 | 15 | 1 | 6 | 0.042489483 | 0.029203187 | 0.035649874 |
| 1 | 2 | 225 | -8.193619 | -8.005769 | -8.162483 | 0 | 0 | 0 | 0.061676150 | 0.059090379 | 0.065691641 |
| 1 | 3 | 375 | -8.136196 | -8.110296 | -8.000481 | 0 | 0 | 0 | 0.091951868 | 0.097511396 | 0.096382338 |
| 2 | 1 | 168 | -32.542859 | -2.555013 | -7.409586 | 66 | 4 | 22 | 0.033209921 | 0.022654729 | 0.022654729 |
| 2 | 2 | 225 | -8.170766 | -7.995562 | -8.114912 | 0 | 0 | 0 | 0.062071371 | 0.058870819 | 0.065813502 |
| 2 | 3 | 375 | -7.972637 | -8.075076 | -8.030821 | 0 | 0 | 0 | 0.093267095 | 0.098156863 | 0.095791308 |

## PNG/CSV landmarks

| Run | Stage | Last stage step | Raw minimum return | At stage step | Raw maximum return | At stage step | Lowest trailing10 | At stage step | Highest trailing10 | At stage step | Visual consistency |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | 1 | 60000 | -47.026034 | 2687 | 4.803217 | 37655 | -45.175853 | 4055 | -1.903362 | 39255 | PASS |
| 1 | 2 | 90000 | -25.187320 | 68000 | -6.429838 | 4000 | -11.100491 | 68400 | -7.500363 | 72400 | PASS |
| 1 | 3 | 150000 | -14.198640 | 41600 | -5.873982 | 98000 | -9.154414 | 42000 | -7.262756 | 400 | PASS |
| 2 | 1 | 60000 | -57.530472 | 4360 | 18.712343 | 34036 | -51.341399 | 4643 | 4.986180 | 40436 | PASS |
| 2 | 2 | 90000 | -9.944610 | 10400 | -6.694968 | 70800 | -8.690440 | 1600 | -7.719133 | 72800 | PASS |
| 2 | 3 | 150000 | -9.480974 | 127600 | -6.617261 | 87200 | -8.532139 | 128400 | -7.257204 | 400 | PASS |

## Learning CSV reconciliation

Learning and episode rows match by Episode and GlobalStep in all six stages, with monotonic global steps and cumulative learning calls. Run 1: 764 rows, final step 300000, LearnCallsTotal 74155. Run 2: 768 rows, final step 300000, LearnCallsTotal 74583. Loss fields have 13 unavailable rows in stage 1 and one at each later stage end for each run. These are omitted from finite-value loss averages, not zero-filled.

The following use the first/last 20 FINITE logged episode loss values within each stage. Critic losses and absolute TD error generally decrease; actor loss increases in stages 1/2 and levels higher in stage 3. This is optimizer telemetry, not evidence of task success. No learning-loss figure is present to visually validate.

| Run | Stage | Finite loss rows | Critic1 first20 | Critic1 last20 | Critic2 first20 | Critic2 last20 | Actor first20 | Actor last20 | Abs TD first20 | Abs TD last20 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 151 | 0.346128122 | 0.009721548 | 0.346534835 | 0.009859368 | 0.522469446 | 1.500698188 | 0.186126358 | 0.074982382 |
| 1 | 2 | 224 | 0.009569404 | 0.007346940 | 0.009806421 | 0.007341423 | 1.551756221 | 2.020361379 | 0.074159802 | 0.061585422 |
| 1 | 3 | 374 | 0.006669942 | 0.004737462 | 0.006704794 | 0.004441598 | 2.069635647 | 2.283955658 | 0.062057828 | 0.051482379 |
| 2 | 1 | 155 | 0.359990249 | 0.049845286 | 0.361265096 | 0.050788012 | 0.499378825 | 2.222339207 | 0.173223487 | 0.101545383 |
| 2 | 2 | 224 | 0.055420916 | 0.026181289 | 0.055525646 | 0.026249740 | 2.338777984 | 3.213723014 | 0.102922270 | 0.080911215 |
| 2 | 3 | 374 | 0.024097341 | 0.013006302 | 0.024251667 | 0.012998891 | 3.253748016 | 3.281358390 | 0.080636764 | 0.065587790 |

## 10k-stage-step bins

| Run | Stage | Bin endpoint | Episodes | Mean return | Waypoints | Median min-error m |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 10000 | 38 | -29.177804 | 0 | 0.045358992 |
| 1 | 1 | 20000 | 25 | -7.950074 | 1 | 0.032761621 |
| 1 | 1 | 30000 | 25 | -7.507572 | 2 | 0.034495242 |
| 1 | 1 | 40000 | 25 | -5.273003 | 6 | 0.032849237 |
| 1 | 1 | 50000 | 25 | -7.085821 | 2 | 0.030113988 |
| 1 | 1 | 60000 | 26 | -5.944336 | 4 | 0.029203187 |
| 1 | 2 | 10000 | 25 | -8.115820 | 0 | 0.060215361 |
| 1 | 2 | 20000 | 25 | -8.271417 | 0 | 0.062598595 |
| 1 | 2 | 30000 | 25 | -8.463837 | 0 | 0.075933090 |
| 1 | 2 | 40000 | 25 | -8.275259 | 0 | 0.084333593 |
| 1 | 2 | 50000 | 25 | -8.374016 | 0 | 0.074267907 |
| 1 | 2 | 60000 | 25 | -8.194001 | 0 | 0.068763836 |
| 1 | 2 | 70000 | 25 | -9.219874 | 0 | 0.053578598 |
| 1 | 2 | 80000 | 25 | -7.833283 | 0 | 0.066712354 |
| 1 | 2 | 90000 | 25 | -8.178255 | 0 | 0.054120107 |
| 1 | 3 | 10000 | 25 | -8.214340 | 0 | 0.088490929 |
| 1 | 3 | 20000 | 25 | -8.058053 | 0 | 0.092630715 |
| 1 | 3 | 30000 | 25 | -8.395613 | 0 | 0.088428301 |
| 1 | 3 | 40000 | 25 | -8.231928 | 0 | 0.088759080 |
| 1 | 3 | 50000 | 25 | -8.335578 | 0 | 0.097406524 |
| 1 | 3 | 60000 | 25 | -8.306576 | 0 | 0.103923392 |
| 1 | 3 | 70000 | 25 | -8.129235 | 0 | 0.101699148 |
| 1 | 3 | 80000 | 25 | -8.216653 | 0 | 0.096382338 |
| 1 | 3 | 90000 | 25 | -8.136711 | 0 | 0.102787499 |
| 1 | 3 | 100000 | 25 | -7.814173 | 0 | 0.074680841 |
| 1 | 3 | 110000 | 25 | -8.391785 | 0 | 0.088970247 |
| 1 | 3 | 120000 | 25 | -8.108453 | 0 | 0.115472297 |
| 1 | 3 | 130000 | 25 | -8.410930 | 0 | 0.088157421 |
| 1 | 3 | 140000 | 25 | -8.132816 | 0 | 0.102095790 |
| 1 | 3 | 150000 | 25 | -8.087776 | 0 | 0.089976464 |
| 2 | 1 | 10000 | 42 | -35.303607 | 3 | 0.038672845 |
| 2 | 1 | 20000 | 25 | -8.570196 | 8 | 0.019489313 |
| 2 | 1 | 30000 | 25 | -4.492808 | 10 | 0.025696036 |
| 2 | 1 | 40000 | 25 | 2.970221 | 22 | 0.015306732 |
| 2 | 1 | 50000 | 25 | 1.604680 | 20 | 0.015759322 |
| 2 | 1 | 60000 | 26 | -6.247789 | 3 | 0.035337484 |
| 2 | 2 | 10000 | 25 | -8.161061 | 0 | 0.060412780 |
| 2 | 2 | 20000 | 25 | -8.180471 | 0 | 0.062678864 |
| 2 | 2 | 30000 | 25 | -8.381138 | 0 | 0.071968509 |
| 2 | 2 | 40000 | 25 | -8.211176 | 0 | 0.081565639 |
| 2 | 2 | 50000 | 25 | -8.097975 | 0 | 0.074256687 |
| 2 | 2 | 60000 | 25 | -8.087586 | 0 | 0.068764359 |
| 2 | 2 | 70000 | 25 | -8.111998 | 0 | 0.053532263 |
| 2 | 2 | 80000 | 25 | -7.896313 | 0 | 0.066417540 |
| 2 | 2 | 90000 | 25 | -8.094811 | 0 | 0.053532532 |
| 2 | 3 | 10000 | 25 | -7.968905 | 0 | 0.093885910 |
| 2 | 3 | 20000 | 25 | -7.976370 | 0 | 0.092648281 |
| 2 | 3 | 30000 | 25 | -7.974758 | 0 | 0.088313766 |
| 2 | 3 | 40000 | 25 | -8.085553 | 0 | 0.088829595 |
| 2 | 3 | 50000 | 25 | -7.996469 | 0 | 0.097441958 |
| 2 | 3 | 60000 | 25 | -8.128956 | 0 | 0.102989692 |
| 2 | 3 | 70000 | 25 | -7.954218 | 0 | 0.102043171 |
| 2 | 3 | 80000 | 25 | -8.132443 | 0 | 0.096680544 |
| 2 | 3 | 90000 | 25 | -7.925736 | 0 | 0.102878494 |
| 2 | 3 | 100000 | 25 | -7.900729 | 0 | 0.079496010 |
| 2 | 3 | 110000 | 25 | -8.054706 | 0 | 0.084736825 |
| 2 | 3 | 120000 | 25 | -8.102904 | 0 | 0.114716266 |
| 2 | 3 | 130000 | 25 | -8.323997 | 0 | 0.087850409 |
| 2 | 3 | 140000 | 25 | -8.073709 | 0 | 0.102109834 |
| 2 | 3 | 150000 | 25 | -8.076443 | 0 | 0.090731675 |

## Input fingerprints

Captured: 2026-12-12T06:04:44.9591651+02:00

| Input | SHA-256 |
|---|---|
| output\td3-dev-20261212-014624-317\episodes.csv | 87EBB95BD8D7A1730C3D72BB5E51F8BD6974D0A3896CC23C30724925BC30F2DD |
| output\td3-dev-20261212-014624-317\learning.csv | 16C5400777E97E73FA995374A5BA96DE62CCD9E1C72D9EF67E120284ADB363E8 |
| output\td3-dev-20261212-014624-317\plots\stage-1.png | CB0E5C226D692AAAAAEFC140290085A411F9E452F755506331493AA1F23F20CA |
| output\td3-dev-20261212-014624-317\plots\stage-2.png | 1FB178D1BCFC08D8143EF800462CE7C80DD0AABE75AE2BDA3555A5F334F58C6D |
| output\td3-dev-20261212-014624-317\plots\stage-3.png | 759254FCE10B1F8B406291A81183FFFF0102C81ECCAD8B9181DECAC35D3CF42F |
| output\td3-dev-20261212-014624-317\source\scripts\td3\td3_train.m | 6C54DEE966AA2F2DA488C5DBFDB7E101D1F7CE1CBBEC5E69724A99336AADF9FE |
| output\td3-dev-20261212-043248-131\episodes.csv | 3848F02D07EBF1F02CD4D0D0DAF674488924C484B07F4678DD5ED7123090563B |
| output\td3-dev-20261212-043248-131\learning.csv | C07B288100EEB7C98A8CF5231EC6ADE8AE95874EC704702688C2C6289A7716F1 |
| output\td3-dev-20261212-043248-131\plots\stage-1.png | BA62A736417FBEDF10F5DB529AE2E30EC7881D8C4AF51A0C66E0A54C76AB5B60 |
| output\td3-dev-20261212-043248-131\plots\stage-2.png | 9A3720B4F4FF32CB194AEC86EB9B98DCB61D71EDE21C26F6120F15EB91E8CB56 |
| output\td3-dev-20261212-043248-131\plots\stage-3.png | 7BAA011C309F2BCA8E16E2AE9791EFE4A789E6A92C6218948A9A8C0D65EF62D2 |
| output\td3-dev-20261212-043248-131\source\scripts\td3\td3_train.m | 296327DC4A71E54C73D6D0404614EB5CE722B441957CEA154EB931BD8EB7ABA1 |
