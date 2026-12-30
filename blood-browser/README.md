# Blood Browser vs WKWebView on macOS

Can a headless browser save memory when you keep 50 tabs open in a desktop window? I tried [Blood Browser v0.1.13](https://github.com/context-dot-dev/blood-browser/releases/tag/v0.1.13) in an AppKit window and compared it with WKWebView. The Blood prototype used more memory in all three runs. **Why did its footprint vary so much between runs?** Suggestions and reproductions are welcome in [Issues](https://github.com/mcgri/experiments/issues).

## At 50 tabs

Physical footprint in MiB, measured 1.5 seconds after opening the last tab on an M4 Pro Mac with 24 GB of memory.

| Run | Blood prototype | WKWebView |
| --- | ---: | ---: |
| [Blood first](results/results.txt) | 2,499.1 | 1,394.3 |
| [WebKit first](results/reverse.txt) | 5,097.4 | 1,407.4 |
| [Blood first, repeated](results/settled.txt) | 3,818.5 | 1,386.2 |

The last run also sampled ten seconds later. Blood stayed at 3,818.5 MiB and WebKit dropped to 1,372.7 MiB.

## Reproduce

Use an Apple Silicon Mac with a graphical session, Swift command line tools, Node (tested with 25), Python 3 and sandbox-exec. The build downloads the arm64 release and verifies its SHA-256 before unpacking it. Review the scripts before running. The demo only uses a local test page. The [launcher](engine) restricts outbound IP traffic and access to /Users, but provides limited isolation. Keep untrusted content and sensitive data out of this prototype.

```sh
git clone https://github.com/mcgri/experiments.git
cd experiments/blood-browser
./build.sh
python3 measure.py
# Repeat with the order reversed
python3 measure.py webkit blood
```

Allow several GB of free memory. The windows close automatically. To explore manually, run `./BarcLab blood` or `./BarcLab webkit`. Click New tab, save a walk, type a note, scroll and switch tabs. Use the window close button to quit.

## What the numbers include

- [AppKit host](main.swift) keeps each tab alive. Each copy of the [offline fixture](page.html) generates 60 stops with JavaScript. The host captures a snapshot of each page before opening the next. No automatic tab sleeping.
- [Blood bridge](bridge.mjs) uses one Node process and a private DevTools pipe. Each tab gets a target. Input triggers a fresh PNG at 960 × 640 pixels. WKWebView renders directly at 960 × 640 points, with Retina snapshots on the test Mac.
- [Sampler](measure.py) sums macOS physical footprint for the app and descendants, including Node and Blood workers. It also counts unique WebKit content processes via a private testing property that could change between macOS versions. Separate WebKit GPU and network services are omitted. This biases the accounting in WebKit’s favour.
- Output columns are engine, tab count, process count, MiB, cumulative CPU seconds and elapsed seconds including deliberate waits. The first two logs omit CPU. The current script also prints a final settled row at 50 tabs.

This compares two desktop prototypes. A sequential crawl has a different workload. I’d particularly like to hear how to account for all WebKit services, reduce Blood’s per-tab costs, and measure the overhead of the PNG bridge separately.
