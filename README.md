# Janma 0.1.0

Janma is an independent, offline Vedic astrology app for macOS. The included app is built for Apple Silicon and targets macOS 14 or later.

## Open the app

Open **Janma.app** from the unzipped folder. The local build uses an ad hoc signature. If Gatekeeper blocks the packaged app, build and run it locally from the included source:

```sh
./build.sh
open .build/Janma.app
```

The build requires Apple's Swift and Clang tools. It uses the bundled Swiss Ephemeris C sources and runs offline. The build script targets the architecture of the Mac that runs it. The included reference checks run automatically after building.

## Calculate a chart

The app opens on a sample birth in Hyderabad. Enter the birth's local date and time, an IANA zone such as `Asia/Kolkata`, and signed decimal coordinates (north/east positive). Use the later-time toggle for the second occurrence of a repeated clock time. The header displays the resolved UTC instant and the selected settings.

- **Charts** shows Rāśi (D1) and Navāṃśa (D9) in North or South Indian layout.
- **Positions** shows the lagna, seven classical planets, Rahu and Ketu, sidereal degrees, divisional signs, nakshatra, pāda, and motion.
- **Daśā** shows Vimshottari mahādaśās and expandable antardaśās over the 120 years from birth. Dates use UTC and a fixed 365.25-day year. The birth period is clipped to its balance after birth.

The first build supports Gregorian birth dates from 1850 through 2150, three ayanāṃśas (Lahiri, Raman, Krishnamurti), and mean or true lunar nodes. It uses Swiss Ephemeris 2.10.03 with the built-in Moshier ephemeris. It treats UTC as UT for ephemeris input. Historical cases depend on the Mac's time-zone records for the selected zone.

## Development plan

1. **0.1** delivers chart calculation and display. The sample longitudes and ascendant are compared with the same release's standalone `swetest`. Additional checks cover local-time conversion, one D9 and nakshatra placement, and daśā interval coverage.
2. **Compatibility** compares a set of reference charts directly against Jagannatha Hora with identical calculation settings. Include charts near sign, varga, and nakshatra boundaries, compare daśā transition times, and investigate differences in ayanāṃśa, node and year conventions.
3. **Chart library** adds local save and reopen, place lookup, and tested import from actual `.jhd` samples.

## Swiss Ephemeris

Swiss Ephemeris is by Astrodienst AG. The included engine is used under its AGPL option. See the notices and license text in `Vendor/SwissEphemeris`. The app and corresponding build source are included together for this build.
