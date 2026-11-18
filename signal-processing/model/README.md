# MATLAB readout model

This model simulates the whole readout over time. The fork sits in liquid 3He at a known temperature. The electronics drive it, measure it and estimate its temperature, and the result is compared with the true temperature. The same fork, noise and cooldown are used for four tracking methods: VNA, PLL, PLL with recalibration, and DFRT.

Run `run_sim.m` for one method, or `compare_methods.m` for all four. The default run holds 30 mK for 10 s, then cools to 5 mK over 10 minutes. It takes a minute or two per method and needs the Control System Toolbox.

Time moves in 10 ms blocks. In each block the fork is set to that moment's temperature, driven at the frequency the tracker asked for, and measured. Then the tracker picks the next frequency.

## The fork

**`fork_params.m`** models how helium changes the fork with temperature.
- Width grows as the helium gets colder: `width = A/T` (read off Blaauwgeers et al. 2007)
- Width sets the damping: `Rm = 2π·Lm·width`
- Helium dragged along by the tines adds mass: `Lm = Lm0·(1 + width/f0)`

**`fork_filter.m`** models the fork as a circuit (Rm, Lm, Cm in series) and turns it into a digital filter.
- `I/V = sCm / (s²LmCm + sRmCm + 1)`, discretized with `c2d` (zero-order hold)

**`width_to_T.m`** turns a measured width back into temperature with the same law: `T = A/width`.

## The electronics

**`make_drive.m`** models the DDS: one sine (VNA, PLL) or two (DFRT), with the phase carried smoothly from block to block.

**`frontend.m`** models everything from the fork to the TIA output.
- Leakage through the C0 cancellation mismatch: `i = dC·dV/dt`
- Amplifier input noise: white, 0.6 pA/√Hz (from LTspice)
- TIA: `Vout/Iin = −Rf / (1 + sRfCf)`

**`tia_filter.m`** is the TIA as a digital filter, written out by hand so it can be rebuilt every block: `y[n] = a·y[n−1] − Rf(1−a)·x[n−1]`, with `a = exp(−dt/RfCf)`.

**`adc.m`** models the gain stage and ADC: multiply by G, clip at full scale, round to 16 bits.

**`drift_params.m`** models the readout box warming up after power-on. Each part drifts by its temperature coefficient: `value = value0·(1 + tc·ΔT)`, with `ΔT = 10 K·(1 − e^(−t/15 min))`.

## Signal processing

**`lockin.m`** models the firmware lock-in. It multiplies the samples by the cos and sin of the drive and low-pass filters the products. That leaves X and Y, which give the amplitude `√(X² + Y²)` and the phase `atan2(Y, X)` at the drive frequency.

**`lorentz_fit.m`** finds f0, the width and the C0 leakage from a sweep. The lock-in sees the fork's Lorentzian plus a leakage background, `Z = B + K / (1 + j·2(f − f0)/width)`. Multiplying out gives an equation that is linear in three unknowns, so one least-squares solve returns everything. Once the leakage is known it is subtracted, and the fork alone is fitted: `1/Z` is then a straight line in f.

## Tracking methods

**`tracker_vna.m`** steps the drive across the peak (25 points, ±3 widths), waits about 5 time constants at each point (`τ = 1/(π·width)`), and fits the result with `lorentz_fit`. That gives one reading per sweep, about every second. Sweeps 2 to 4 also measure the C0 leakage. After that it is held fixed, since it depends only on the capacitor mismatch. The other trackers subtract that same leakage (`B·f`) from every reading.

**`tracker_pll.m`** finds the peak with VNA sweeps, then holds the drive on resonance by keeping the phase constant. Each block it moves the frequency by about `(phase error)·width/2`. It gets the width from the amplitude, since on resonance `A ∝ 1/Rm`. A one-time calibration from the sweeps turns amplitude into width.

**`tracker_pllcal.m`** is the same PLL, but every 60 s it pauses for one VNA sweep (about 3 s) and blends the result into its calibration: `cal = 0.75·cal + 0.25·new`. This lets it follow slow changes the plain PLL can't see, like Lm growing on cooling, at the cost of a little noise from each sweep.

**`tracker_dfrt.m`** drives two tones, one on each side of the peak. One loop moves the center until both tones have equal amplitude. A second loop moves the spacing until the tones are 90° apart, which happens when the spacing equals the width. The width comes straight from the spacing, with no calibration.

## Running and scoring

**`params.m`** holds every constant, with its source in a comment next to it.

**`simulate.m`** is the time loop. It also picks the PGA gain so the largest signal plus noise fits in the ADC.

**`evaluate.m`** compares the estimated and true temperature. It reports the mean error (bias) and RMS error in temperature bands, and plots temperature, error, frequency and box warm-up.

## Decision breakdown

Results from the default run: 10 minute cooldown from 30 to 5 mK, no C0 leakage, before leakage subtraction was added (rerun `compare_methods.m` to refresh). Bias is the mean error, and noise is the RMS error, both over the whole cooldown.

| | VNA | PLL | PLL + recal | DFRT |
|---|---|---|---|---|
| Bias | −0.03 to +0.15 mK | −0.14 to +0.06 mK | −0.17 to 0 mK | −0.11 to +0.11 mK |
| Noise (RMS) | 0.55 to 0.92 mK | 0.21 to 0.26 mK | 0.23 to 0.27 mK | 0.40 to 0.44 mK |
| New reading every | ~1.2 s | 10 ms | 10 ms (held 3 s per minute) | 10 ms |
| Needs calibration | No | Once at start-up | Repeats it every minute | No |
| Firmware | Sweep and fit | Sweep, fit, one PI loop | PLL plus a timer | Two lock-in channels, two loops |

What the model shows:
- All four meet ±1 mK and the 30 s poll limit here, but VNA gets close to the limit at 5 to 7 mK (0.92 mK RMS) because the signal shrinks as the fork cools.
- The PLL is the most precise. It sits on the peak and gets the full signal, while DFRT's tones sit at about 70% of the peak.
- Calibration drift is small with these parts. The Lm change causes about −0.05 mK at 5 mK, and electronics warm-up causes about 0.002 mK. That is why recalibrating every minute doesn't help yet: each sweep adds about as much noise as it removes drift. It becomes worth it if the real drift turns out larger, and it can run much less often (once per cooldown, or every hour).
- C0 leakage is the biggest risk for every method. Without subtraction, 0.1 pF of mismatch put VNA, PLL and DFRT more than 1 mK off. All four now measure it in the start-up sweeps and subtract it. To test that, set `p.dC = 0.1e-12` in `run_sim.m` or `compare_methods.m`.

The model points to a PLL with periodic recalibration sweeps: it is the most precise, the firmware is simple (a software PI loop writing the DDS frequency), and the recalibration sweeps reuse the VNA code and protect against drift the model doesn't include.
