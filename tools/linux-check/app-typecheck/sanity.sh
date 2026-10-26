#!/bin/bash
# Sanity check: the harness must report deliberately broken code in App and Widget files (cross-module API misuse,
# SwiftUI misuse, OSLog interpolation). SIL-stage errors (data races) are covered by sanity-sil.sh. Copies src-app / src-widget, injects errors, expects each to be reported.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
T=$OUT/sanity
rm -rf "$T"; mkdir -p "$T/app" "$T/widget"
cp "$OUT"/src-app/*.swift "$T/app/"
cp "$OUT"/src-widget/*.swift "$T/widget/"
cat > "$T/app/zz_injected.swift" <<'EOF'
import SwiftUI
import AppCore
import AppPresentation
import Storage
import os

struct InjectedView: View {
    let model: HomeReadoutsModel
    var body: some View {
        VStack {
            Text(model.noSuchReadout)                 // E1: missing AppPresentation member
        }
        .frame(widht: 3)                               // E3: misspelled SwiftUI label
    }
}

struct InjectedText: View {
    var body: some View {
        Text(42)                                       // E2: Text has no Int initializer
    }
}

func injectedLog(_ logger: Logger, _ step: OnboardingStep) {
    logger.info("step \(step)")                       // E5: OSLog interpolation of a non-CustomStringConvertible enum
}
EOF
cat > "$T/widget/zz_injected.swift" <<'EOF'
import SwiftUI
import WidgetCore

struct InjectedWidgetView: View {
    var body: some View {
        Text(WidgetCopy.noSuchCopy.text(.english))    // W1: missing WidgetCore member
    }
}
EOF
flags=(-typecheck -continue-building-after-errors -j 3 -swift-version 6 -I "$M" -Xfrontend -import-module -Xfrontend AppleFoundation
       -Xfrontend -import-module -Xfrontend CoreGraphics)
"$SW" "${flags[@]}" -module-name Longroad -D DEBUG -D LONGROAD_APP "$T"/app/*.swift 2>&1 | grep -E 'zz_injected.swift:[0-9]+:[0-9]+: error' | sort -u
"$SW" "${flags[@]}" -module-name LongroadWidget -D DEBUG "$T"/widget/*.swift 2>&1 | grep -E 'zz_injected.swift:[0-9]+:[0-9]+: error' | sort -u
