import Foundation
import SceneEngine
import VitalsCore

/// The words themselves (`WidgetFacts`), in the app's two languages. English is written to stand on the small widget's 150 pt at 14 pt,
/// the longest scaled a little (`WidgetWordsWidthTests`). Home's own sentences are not here: they come with the picture.
extension WidgetFacts {

    /// The control over him and over the line, for VoiceOver: a button whose value is all the picture says (`WidgetLine.spoken`).
    public static let control = LocalizedCopy(en: "What the picture says", zhHans: "画里说了什么")
    /// The small line under the one at rest until the widget has answered a few touches (`WidgetTap.teaches`).
    public static let tapHint = LocalizedCopy(en: "Tap for more", zhHans: "点一下看更多")
    /// What the widget is, in the add-widget gallery (section 3.8.4). With the build's still widget it does not move
    /// (`DrawnFigureMotionSwitch.buildIsStill`), and its sentence does not say so.
    public static let galleryDescription = LocalizedCopy(
        en: "Your recovery and energy in one moving picture. Tap for more.", zhHans: "恢复和精力，都在一幅会动的画里。点一下看更多。"
    )
    public static let stillGalleryDescription = LocalizedCopy(
        en: "Your recovery and energy in one picture. Tap for more.", zhHans: "恢复和精力，都在一幅画里。点一下看更多。"
    )
    /// Between the words read as one text.
    static let stop = LocalizedCopy(en: ". ", zhHans: "。")

    /// The names of the numbers in the lines.
    enum Name {
        static let asleep = "A"
        static let usual = "B"
        static let clock = "X"
        static let typical = "T"
        static let goal = "G"
        static let nights = "N"
        static let hours = "H"
        static let minutes = "M"
    }

    /// The lines at rest that do not say why he looks so.
    enum Rest {
        static let asUsual = LocalizedCopy(en: "Slept {A}, as usual", zhHans: "睡了 {A}，和平常一样")
        static let easyDayLowRecovery = LocalizedCopy(en: "Low recovery: take it easy", zhHans: "恢复偏低，今天轻松点")
        static let easyDayVeryLowRecovery = LocalizedCopy(en: "Very low recovery: easy day", zhHans: "恢复很低，今天轻松点")
        static let lowThisEvening = LocalizedCopy(en: "Low energy this evening", zhHans: "今晚精力偏低")
        /// No reading at all yet: the sentence Home has for a night still on its way, and Details' title for it.
        static let nightAwaited = LocalizedCopy(en: "Waiting on sleep data", zhHans: "等待昨晚的数据")
        static let sampleWalk = LocalizedCopy(en: "Take a {M}-min walk", zhHans: "出门走 {M} 分钟")

        static func until(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "High energy until {X}", zhHans: "精力充足，到 {X}")
            case .medium: LocalizedCopy(en: "Medium energy until {X}", zhHans: "精力一般，到 {X}")
            case .low: LocalizedCopy(en: "Low energy until {X}", zhHans: "精力偏低，到 {X}")
            }
        }

        static func today(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "High energy today", zhHans: "今天精力充足")
            case .medium: LocalizedCopy(en: "Medium energy today", zhHans: "今天精力一般")
            case .low: LocalizedCopy(en: "Low energy today", zhHans: "今天精力偏低")
            }
        }
    }

    /// The lines while a focus session runs. Without a known end they are the Live Activity's words (`WidgetCopy.focusing`, `exercising`).
    enum Focus {
        static let until = LocalizedCopy(en: "Focus until {X}", zhHans: "专注到 {X}")
        static let walkUntil = LocalizedCopy(en: "Walk until {X}", zhHans: "走到 {X}")
    }

    /// Why he looks so, cause first: "you", because nobody was sure that the old man was meant to be them.
    enum Why {
        static let childSleptHours = LocalizedCopy(en: "Slept {A}, so you’re a kid", zhHans: "睡了 {A}，像小孩")
        static let childSlept = LocalizedCopy(en: "Slept more, so you’re a kid", zhHans: "昨晚睡得多，今天像小孩")
        static let childNight = LocalizedCopy(en: "Rested well, so you’re a kid", zhHans: "昨晚歇得好，今天像小孩")
        static let childMoved = LocalizedCopy(en: "Moved more, so you’re a kid", zhHans: "昨天动得多，今天像小孩")
        static let oldSleptHours = LocalizedCopy(en: "Slept {A}, so you look old", zhHans: "睡了 {A}，显老")
        static let oldSlept = LocalizedCopy(en: "Slept less, so you look old", zhHans: "昨晚睡得少，今天显老")
        static let oldNight = LocalizedCopy(en: "Poor rest, so you look old", zhHans: "昨晚没歇好，今天显老")
        static let oldLate = LocalizedCopy(en: "Late to bed, so you look old", zhHans: "昨晚睡得晚，今天显老")
        static let oldMoved = LocalizedCopy(en: "Moved less, so you look old", zhHans: "昨天动得少，今天显老")
        static let oldStrain = LocalizedCopy(en: "Hard nights, so you look old", zhHans: "这几晚没歇好，今天显老")

        static let child = LocalizedCopy(en: "Like a kid today", zhHans: "今天像个小孩")
        static let usualSelf = LocalizedCopy(en: "Your usual self today", zhHans: "今天和平常一样")
        static let old = LocalizedCopy(en: "Looking old today", zhHans: "今天有点显老")
        static let unwell = LocalizedCopy(en: "Unwell: rest today", zhHans: "身体不适，多休息")
        static let travelling = LocalizedCopy(en: "Traveling today", zhHans: "今天在路上")

        /// Why he is a child or an old man, where the last nights or the day before gave the reason; nil otherwise. The causes an age can
        /// have are those the app shows (`FigureAgeReadout.shownReason`).
        static func reason(_ level: FigureAgeLevel, _ cause: FigureAgeCause?) -> LocalizedCopy? {
            switch (level, cause) {
            case (.child, .sleepLength?): childSlept
            case (.child, .nightHeart?): childNight
            case (.child, .movement?): childMoved
            case (.old, .sleepLength?): oldSlept
            case (.old, .nightHeart?): oldNight
            case (.old, .lateBedtime?): oldLate
            case (.old, .movement?): oldMoved
            case (.old, .strain?): oldStrain
            default: nil
            }
        }

        /// Who he is today, without a reason. nil without an age, and for a grown-up without a cause: that is body age turned off, a
        /// setting and not something the night did.
        static func plain(_ level: FigureAgeLevel?, _ cause: FigureAgeCause?) -> LocalizedCopy? {
            switch level {
            case .child: child
            case .middle:
                switch cause {
                case .travel: travelling
                case nil: nil
                default: usualSelf
                }
            case .old: cause == .unwell ? unwell : old
            case nil: nil
            }
        }
    }

    /// What a touch turns the line into: the person's number beside their usual; on an easy day the hill asks for, the headline of the
    /// Recovery page, which the next touch opens. No share of the usual stands on the Home Screen: "12% below" says nothing to whoever has
    /// not looked further, and whoever has finds it on the page (D-UI-28).
    enum Number {
        static let night = LocalizedCopy(en: "Slept {A}, usually {B}", zhHans: "睡了 {A}，平常 {B}")
        static let lowRecovery = LocalizedCopy(en: "Your body needs more rest", zhHans: "身体需要多休息")
        static let veryLowRecovery = LocalizedCopy(en: "Your body needs a real rest", zhHans: "身体需要好好休息")
        static let steps = LocalizedCopy(en: "{T} steps a day, goal {G}", zhHans: "平常每天 {T} 步，目标 {G}")
    }

    /// The words by the sky's piece and in the hill: the app's own names of the two readings.
    enum Picture {
        static let recoveryWaiting = LocalizedCopy(en: "{N}-night recovery: waiting", zhHans: "近 {N} 晚恢复：等数据")
        static let noRecovery = LocalizedCopy(en: "No recovery reading", zhHans: "没有恢复读数")

        static func energy(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "High energy", zhHans: "精力充足")
            case .medium: LocalizedCopy(en: "Medium energy", zhHans: "精力一般")
            case .low: LocalizedCopy(en: "Low energy", zhHans: "精力偏低")
            }
        }

        static func recovery(_ recovery: Recovery) -> LocalizedCopy {
            switch recovery {
            case .good: LocalizedCopy(en: "{N}-night recovery: good", zhHans: "近 {N} 晚恢复：很好")
            case .normal: LocalizedCopy(en: "{N}-night recovery: normal", zhHans: "近 {N} 晚恢复：正常")
            case .low: LocalizedCopy(en: "{N}-night recovery: low", zhHans: "近 {N} 晚恢复：偏低")
            case .veryLow: LocalizedCopy(en: "{N}-night recovery: very low", zhHans: "近 {N} 晚恢复：很低")
            }
        }
    }

    enum Hours {
        static let both = LocalizedCopy(en: "{H}h {M}m", zhHans: "{H} 小时 {M}")
        static let whole = LocalizedCopy(en: "{H}h", zhHans: "{H} 小时")
        static let underAnHour = LocalizedCopy(en: "{M} min", zhHans: "{M} 分钟")
    }

    // MARK: - For the tests

    /// Every line along the top: both languages, no forbidden word, no digit typed in, and the room it has.
    static let lineCatalog: [CopyEntry] = [
        CopyEntry("widget.rest.asUsual", Rest.asUsual),
        CopyEntry("widget.rest.easyDay.lowRecovery", Rest.easyDayLowRecovery),
        CopyEntry("widget.rest.easyDay.veryLowRecovery", Rest.easyDayVeryLowRecovery),
        CopyEntry("widget.rest.low.thisEvening", Rest.lowThisEvening),
        CopyEntry("widget.rest.nightAwaited", Rest.nightAwaited),
        CopyEntry("widget.rest.sample", Rest.sampleWalk),
        CopyEntry("widget.rest.high.until", Rest.until(.high)),
        CopyEntry("widget.rest.medium.until", Rest.until(.medium)),
        CopyEntry("widget.rest.low.until", Rest.until(.low)),
        CopyEntry("widget.rest.high.today", Rest.today(.high)),
        CopyEntry("widget.rest.medium.today", Rest.today(.medium)),
        CopyEntry("widget.rest.low.today", Rest.today(.low)),
        CopyEntry("widget.why.child.sleptHours", Why.childSleptHours),
        CopyEntry("widget.why.child.slept", Why.childSlept),
        CopyEntry("widget.why.child.night", Why.childNight),
        CopyEntry("widget.why.child.moved", Why.childMoved),
        CopyEntry("widget.why.child", Why.child),
        CopyEntry("widget.why.old.sleptHours", Why.oldSleptHours),
        CopyEntry("widget.why.old.slept", Why.oldSlept),
        CopyEntry("widget.why.old.night", Why.oldNight),
        CopyEntry("widget.why.old.late", Why.oldLate),
        CopyEntry("widget.why.old.moved", Why.oldMoved),
        CopyEntry("widget.why.old.strain", Why.oldStrain),
        CopyEntry("widget.why.old", Why.old),
        CopyEntry("widget.why.unwell", Why.unwell),
        CopyEntry("widget.why.usual", Why.usualSelf),
        CopyEntry("widget.why.travelling", Why.travelling),
        CopyEntry("widget.number.night", Number.night),
        CopyEntry("widget.number.recovery.low", Number.lowRecovery),
        CopyEntry("widget.number.recovery.veryLow", Number.veryLowRecovery),
        CopyEntry("widget.number.steps", Number.steps),
        CopyEntry("widget.focus.until", Focus.until),
        CopyEntry("widget.focus.walkUntil", Focus.walkUntil),
    ]

    /// The words by the sky's piece.
    static let energyCatalog: [CopyEntry] = [
        CopyEntry("widget.energy.high", Picture.energy(.high)),
        CopyEntry("widget.energy.medium", Picture.energy(.medium)),
        CopyEntry("widget.energy.low", Picture.energy(.low)),
    ]

    /// The words in the hill.
    static let recoveryCatalog: [CopyEntry] = [
        CopyEntry("widget.recovery.good", Picture.recovery(.good)),
        CopyEntry("widget.recovery.normal", Picture.recovery(.normal)),
        CopyEntry("widget.recovery.low", Picture.recovery(.low)),
        CopyEntry("widget.recovery.veryLow", Picture.recovery(.veryLow)),
        CopyEntry("widget.recovery.waiting", Picture.recoveryWaiting),
        CopyEntry("widget.recovery.none", Picture.noRecovery),
    ]

    /// What stands beside the lines: the control's name, the hint, the parts of a time.
    static let otherCatalog: [CopyEntry] = [
        CopyEntry("widget.control", control),
        CopyEntry("widget.tapHint", tapHint),
        CopyEntry("widget.hours.both", Hours.both),
        CopyEntry("widget.hours.whole", Hours.whole),
        CopyEntry("widget.hours.underAnHour", Hours.underAnHour),
    ]

    /// The gallery's sentences.
    static let galleryCatalog: [CopyEntry] = [
        CopyEntry("widget.gallery", galleryDescription),
        CopyEntry("widget.gallery.still", stillGalleryDescription),
    ]
}
