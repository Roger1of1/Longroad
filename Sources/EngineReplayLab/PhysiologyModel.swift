import Foundation

/// 阶段 B：生活计划 + 注入效应 → 逐夜观测值。纯函数，不取随机数（噪声全在计划里）。
///
/// 夜间通道 = 个人均值 + 季节 + 慢波动 + AR(1) 残差 + 已知扰动 + 注入效应：
/// - 饮酒 n 杯：RHR +2.5·n^0.85 bpm（上限 12）、ln rMSSD −0.065·n^0.85（上限 0.35）、REM −10 分钟/杯、皮温 +0.04 °C/杯、
///   呼吸率几乎不动（+0.03/杯）；次夜残留 25%。WHOOP 4.0 五百万人日：多 1 杯 RHR +2.4…2.8 bpm、HRV −3.3…3.8 ms（规格 5.3 / 7.1）。
/// - 晚睡：相对习惯入睡每晚 1 小时 RHR +1.1 bpm（npj Digit Med 2020，规格 5.3）、ln rMSSD −0.03。
/// - 训练：前一白天 strain 高于 12 起按 (s − 12)/6 计负荷（上限 1.2），次夜 RHR + 负荷 × 个人幅度，再次夜减半（规格 5.2 的 48 小时）。
/// - 时差：RHR +2.5 × 强度、ln rMSSD −0.12 × 强度、睡眠 −45 分钟 × 强度。
/// - 黄体期、热夜：幅度见 `UserTraits`。
/// 睡眠：工作日前夜晚睡的分钟里 60% 从睡眠时长里扣（起床时刻固定），周末前夜只扣 15%；作息不规律注入同时推移入睡与起床。
///
/// 数据口径（`ReplayScenario.DataVariant`）：WHOOP API 的 `resting_heart_rate` 是整数 bpm（仓库里的 WHOOP fixtures 也是 52、54），
/// 生产口径按整数给；`unroundedRHR` 不取整。`noiseOnly` 关掉上面全部已知扰动与季节、慢波动的**生理**效应、也不缺数据，
/// 只留 AR(1) 噪声与取整；作息与白天行为的日程（周末推迟、出行步数）照旧，标签照打。`hrvWander` / `hrvWanderSinusoid` 在生产口径上
/// 给 ln rMSSD 加月尺度慢波动（`HRVWander`，裁定 R-F3 的慢波动空跑），其余一切同生产口径。
public enum PhysiologyModel {

    public static func observe(
        user: SyntheticUser, effects: [InjectedEffect], data: ReplayScenario.DataVariant = .production
    ) -> [NightObservation] {
        let user = user.realized(for: data)
        return observe(user: user, effects: effects, data: data, lifestyle: LifestyleNightEffects.of(user: user))
    }

    /// 同上，阶段 7 人群的逐夜生活成分（夏令时、晚间咖啡因、晚锻炼）由调用方给（测试用它换掉成分）；nil = 没有（阶段 6 人群）。
    public static func observe(
        user: SyntheticUser, effects: [InjectedEffect], data: ReplayScenario.DataVariant, lifestyle: LifestyleNightEffects?
    ) -> [NightObservation] {
        // A realism data variant reads the variant person (`SyntheticUser.realized`); every other variant the person as given.
        let user = user.realized(for: data)
        let wander = HRVWander.values(for: user, data: data)
        return user.nights.indices.map { night in
            observe(
                night: night, user: user, load: EffectLoad(effects: effects, night: night), data: data,
                hrvWander: wander?[night], lifestyle: lifestyle
            )
        }
    }

    private static func observe(
        night d: Int, user: SyntheticUser, load: EffectLoad, data: ReplayScenario.DataVariant, hrvWander: Double?,
        lifestyle: LifestyleNightEffects?
    ) -> NightObservation {
        let traits = user.traits
        let plan = user.nights[d]
        let previous = d > 0 ? user.nights[d - 1] : nil
        let beforePrevious = d > 1 ? user.nights[d - 2] : nil
        let sleepTraits = traits.sleep
        let p = traits.physiology
        let seasonal = traits.seasonal
        let wander = traits.wander
        let noise = plan.noise
        // `noiseOnly` 把生理扰动的开关全部关掉；日程（入睡推迟、出行）不受影响。
        let physiologyOn: Double = data == .noiseOnly ? 0 : 1
        let season = plan.seasonal * physiologyOn
        let drinks = Double(plan.drinks) * physiologyOn
        let previousDrinks = Double(previous?.drinks ?? 0) * physiologyOn
        let jetlag = plan.jetlag * physiologyOn
        let luteal = plan.lutealWeight * physiologyOn
        let hot: Double = plan.isHotNight ? physiologyOn : 0
        // 阶段 7 人群的逐夜生活成分（`LifestyleNightEffects`）；阶段 6 人群为 0，下面几处都是加在式子最后，逐位与加它之前相同。
        let extraSleep = (lifestyle?.totalSleepMinutes[d] ?? 0) * physiologyOn
        let extraLnRMSSD = (lifestyle?.lnRMSSD[d] ?? 0) * physiologyOn
        let extraRHR = (lifestyle?.restingHeartRate[d] ?? 0) * physiologyOn
        // 高原行跨时区时当夜的时区（阶段 7 Task 2）；其余场景为 0。
        let offsetSeconds = plan.offsetSeconds + load.timezoneShiftHours * 3600

        // —— 入睡与睡眠结构 ——
        let isWeekendNight = plan.nightWeekday == 4 || plan.nightWeekday == 5
        let nextDayIsWorkday = !isWeekendNight && !plan.isHoliday
        let socialDelay = (isWeekendNight ? sleepTraits.weekendOnsetDelay : 0) + (plan.isHoliday ? 30 : 0)
        let drinkDelay = plan.drinks > 0 ? 15 * Double(min(plan.drinks, 4)) : 0
        let plannedDelay = socialDelay + drinkDelay + plan.randomLateMinutes + plan.jetlagOnsetShift
        let onsetNoise = sleepTraits.onsetSD * noise.onset
        let irregular = load.irregularitySD * noise.irregularity
        let onsetMinutes = sleepTraits.habitualOnsetMinutes + plannedDelay + onsetNoise + irregular
        let lateHours = max(0, plannedDelay + onsetNoise + irregular) / 60 * physiologyOn

        let compression = nextDayIsWorkday ? 0.6 : 0.15
        let drinksCapped = min(drinks, 5)
        let totalSleep: Double
        if let realismSleep = user.realism?.sleep {
            // TS-6 realism G5 (preregistration section 3.6): a short night's total sleep is drawn (its onset unchanged, the wake
            // time earlier); otherwise the share of the onset deviation applies both ways (an early night lengthens sleep as a
            // late one shortens it), and the lower clamp is 60 minutes.
            if let short = realismSleep.shortNights[d] {
                totalSleep = short
            } else {
                let share = nextDayIsWorkday ? realismSleep.workdayShare : 0.15
                totalSleep = clamp(
                    sleepTraits.totalSleepMean
                        + (isWeekendNight ? sleepTraits.weekendExtraSleep : 0)
                        + season * seasonal.totalSleep
                        - share * (plannedDelay + onsetNoise)
                        - 8 * drinksCapped
                        - 45 * jetlag
                        + sleepTraits.totalSleepSD * noise.totalSleep
                        + extraSleep,
                    RealismModel.minimumSleepMinutes, 660
                )
            }
        } else {
            totalSleep = clamp(
                sleepTraits.totalSleepMean
                    + (isWeekendNight ? sleepTraits.weekendExtraSleep : 0)
                    + season * seasonal.totalSleep
                    - compression * max(0, plannedDelay + onsetNoise)
                    - 8 * drinksCapped
                    - 45 * jetlag
                    + sleepTraits.totalSleepSD * noise.totalSleep
                    + extraSleep,
                180, 660
            )
        }
        let awake = clamp(sleepTraits.awakeMean + 8 * noise.awake, 5, 120)
        let rem = clamp(
            sleepTraits.remFraction * totalSleep - 10 * drinksCapped - 10 * load.shape + 12 * noise.rem,
            0, 0.4 * totalSleep
        )
        let slowWave = clamp(
            sleepTraits.slowWaveMean * totalSleep / sleepTraits.totalSleepMean + sleepTraits.slowWaveSD * noise.slowWave,
            5, 0.35 * totalSleep
        )
        let localMidnight = TimeInterval(plan.dayNumber * 86_400 - offsetSeconds)
        let onset = Date(timeIntervalSince1970: localMidnight + (23 * 60 + onsetMinutes) * 60)
        let sleepEnd = onset.addingTimeInterval((totalSleep + awake) * 60)

        // —— 夜间生理 ——
        let trainingDose = physiologyOn * (
            trainingLoad(strain: previous?.daytimeStrain) + 0.5 * trainingLoad(strain: beforePrevious?.daytimeStrain)
        )
        let menstrual = traits.menstrual

        let rhr = p.rhrMean
            + season * seasonal.rhr
            + physiologyOn * wander.rhr * noise.wanderRHR
            + p.rhrSD * noise.rhr
            + drinkRHR(drinks) + 0.25 * drinkRHR(previousDrinks)
            + 1.1 * lateHours
            + p.trainingRHR * trainingDose
            + 2.5 * jetlag
            + luteal * (menstrual?.lutealRHR ?? 0)
            + hot * p.hotNightRHR
            + load.rhr
            + extraRHR
        let lnRMSSDWithoutWander = p.lnRMSSDMean
            - season * seasonal.lnRMSSD
            + p.lnRMSSDSD * noise.lnRMSSD
            - drinkLnRMSSD(drinks) - 0.25 * drinkLnRMSSD(previousDrinks)
            - 0.03 * lateHours
            - p.trainingLnRMSSD * trainingDose
            - 0.12 * jetlag
            - luteal * (menstrual?.lutealLnRMSSD ?? 0)
            - 0.08 * hot
            - load.lnRMSSDDrop
            + extraLnRMSSD
        // 慢波动只在两个慢波动口径上加；别的口径不做这次加法，逐位与加它之前相同。
        let lnRMSSD = hrvWander.map { lnRMSSDWithoutWander + $0 } ?? lnRMSSDWithoutWander
        let respiratory = p.respiratoryMean
            + p.respiratorySD * noise.respiratoryRate
            + luteal * (menstrual?.lutealRespiratoryRate ?? 0)
            + 0.03 * drinks
            + load.respiratoryRate
        let skinTemp = p.skinTempMean
            - season * seasonal.skinTemp
            + p.skinTempSD * noise.skinTemp
            + luteal * (menstrual?.lutealSkinTemp ?? 0)
            + 0.04 * drinks
            + hot * p.hotNightSkinTemp
            + load.skinTemp
        let spo2 = min(100, p.spo2Mean + p.spo2SD * noise.spo2 - 0.1 * drinks - 0.8 * load.shape - load.spo2Drop)

        // —— 醒来之后的白天 ——
        let daytimeWeekday = (plan.nightWeekday + 1) % 7
        let isWeekendDay = daytimeWeekday == 5 || daytimeWeekday == 6
        let illness = load.infectionShape
        let daytime = traits.daytime
        let logSteps = log(daytime.stepsMean)
            - season * seasonal.stepsRelative
            + (isWeekendDay ? daytime.weekendStepsRelative : 0)
            + (plan.isHoliday ? 0.05 : 0)
            + (plan.isOnTrip ? 0.10 : 0)
            + physiologyOn * wander.stepsRelative * noise.wanderSteps
            + daytime.weeklyShockSD * noise.weekShock
            + daytime.stepsLogSD * noise.steps
        let steps = max(200, exp(logSteps) * (1 - 0.35 * illness) + load.steps)
        let walkingSpeed = daytime.walkingSpeedMean
            - season * seasonal.walkingSpeed
            + physiologyOn * wander.walkingSpeed * noise.wanderWalkingSpeed
            + daytime.walkingSpeedSD * noise.walkingSpeed
        let vo2Max = daytime.vo2MaxMean
            - season * seasonal.vo2Max
            + physiologyOn * wander.vo2Max * noise.wanderVO2Max
            + load.vo2Max
            + daytime.vo2MaxMeasurementSD * noise.vo2MaxMeasurement
        let stand = clamp((daytime.standHoursMean + 2 * noise.standHours).rounded(), 0, 18)
        // 生病的白天休息：strain 压到 8 以下（不会被当成训练日）。
        let strain = illness > 0.3 ? min(plan.daytimeStrain, 8) : plan.daytimeStrain

        // 急性簇前后强制戴着；`noiseOnly` 不缺任何数据。The realism real-wear variants (V7r, V7ar) do not force it.
        let complete = (load.forcesWorn && user.realism?.forcedWear != false) || data == .noiseOnly
        let watchMissing = plan.isWatchMissing && data != .noiseOnly
        // Apple 单持（车道 I Task 29）：WHOOP 的 SpO2 / 皮温缺失不适用（Apple 的缺失在 `AppleReadingModel` 里按机型与戴表另算）。
        let whoopMissingApplies = !data.isAppleWatch
        // WHOOP 读数的系统差（`.whoopStep`）只进 WHOOP 读数；Apple 单持取潜在睡眠 RHR、不取整（设备偏移与噪声在 `AppleReadingModel`）。
        let whoopRHR = rhr + load.whoopRHROffset
        return NightObservation(
            isRecorded: plan.isRecorded || complete,
            isRecoveryUnscored: plan.isRecoveryUnscored && !complete,
            onset: onset,
            sleepEnd: sleepEnd,
            totalSleepMinutes: totalSleep,
            remMinutes: rem,
            slowWaveMinutes: slowWave,
            awakeMinutes: awake,
            respiratoryRate: respiratory,
            // WHOOP 读数的系统差（`.whoopStep`）只进读数，不进生理（阶段 7 Task 2）。
            restingHeartRate: data.isAppleWatch ? rhr : (data == .unroundedRHR ? whoopRHR : whoopRHR.rounded()),
            hrvRMSSD: exp(lnRMSSD),
            spo2: plan.isSpO2Missing && !complete && whoopMissingApplies ? nil : spo2,
            skinTemp: plan.isSkinTempMissing && !complete && whoopMissingApplies ? nil : skinTemp,
            strain: strain,
            steps: steps,
            walkingSpeed: plan.isWalkingSpeedMissing && data != .noiseOnly ? nil : walkingSpeed,
            vo2Max: plan.hasVO2MaxEstimate && !watchMissing ? vo2Max : nil,
            standHours: watchMissing ? nil : stand,
            hasNap: plan.hasNap,
            timezoneOffsetSeconds: offsetSeconds
        )
    }

    // MARK: - 扰动剂量

    static func drinkRHR(_ drinks: Double) -> Double {
        drinks > 0 ? min(2.5 * pow(drinks, 0.85), 12) : 0
    }

    static func drinkLnRMSSD(_ drinks: Double) -> Double {
        drinks > 0 ? min(0.065 * pow(drinks, 0.85), 0.35) : 0
    }

    /// 前一白天 strain 的训练负荷：(s − 12)/6，截到 [0, 1.2]。
    static func trainingLoad(strain: Double?) -> Double {
        guard let strain else { return 0 }
        return clamp((strain - 12) / 6, 0, 1.2)
    }

    static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(max(value, lower), upper)
    }
}
