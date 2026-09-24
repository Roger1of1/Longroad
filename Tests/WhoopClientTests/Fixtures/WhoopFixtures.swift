import Foundation

/// 按 WHOOP OpenAPI 的真实形状构造的响应体。
/// 注意 `score` 只在 SCORED 时出现，`user_calibrating` 在 `score` 内部。
enum WhoopFixtures {

    static let scoredRecovery = Data("""
    {
      "cycle_id": 93845,
      "sleep_id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-11T14:02:15.203Z",
      "updated_at": "2026-09-11T14:02:15.203Z",
      "score_state": "SCORED",
      "score": {
        "user_calibrating": false,
        "recovery_score": 44,
        "resting_heart_rate": 52,
        "hrv_rmssd_milli": 61.5,
        "spo2_percentage": 96.3,
        "skin_temp_celsius": 33.2
      }
    }
    """.utf8)

    static let calibratingRecovery = Data("""
    {
      "cycle_id": 93846,
      "sleep_id": "aaaaaaaa-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-12T14:02:15.203Z",
      "updated_at": "2026-09-12T14:02:15.203Z",
      "score_state": "SCORED",
      "score": {
        "user_calibrating": true,
        "recovery_score": 60,
        "resting_heart_rate": 54,
        "hrv_rmssd_milli": 58.0,
        "spo2_percentage": 95.1,
        "skin_temp_celsius": 33.4
      }
    }
    """.utf8)

    static let pendingRecovery = Data("""
    {
      "cycle_id": 93847,
      "sleep_id": "bbbbbbbb-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-13T14:02:15.203Z",
      "updated_at": "2026-09-13T14:02:15.203Z",
      "score_state": "PENDING_SCORE"
    }
    """.utf8)

    static let cyclePage = Data("""
    {
      "records": [
        {
          "id": 93845,
          "user_id": 10129,
          "created_at": "2026-09-11T06:01:00.000Z",
          "updated_at": "2026-09-11T14:02:15.203Z",
          "start": "2026-09-11T06:00:00.000Z",
          "end": "2026-09-12T06:30:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": {
            "strain": 14.2,
            "kilojoule": 8288.3,
            "average_heart_rate": 68,
            "max_heart_rate": 171
          }
        },
        {
          "id": 93846,
          "user_id": 10129,
          "created_at": "2026-09-12T06:31:00.000Z",
          "updated_at": "2026-09-12T06:31:00.000Z",
          "start": "2026-09-12T06:30:00.000Z",
          "timezone_offset": "-05:00",
          "score_state": "PENDING_SCORE"
        }
      ],
      "next_token": null
    }
    """.utf8)

    static let sleepPage = Data("""
    {
      "records": [
        {
          "id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T14:00:00.000Z",
          "updated_at": "2026-09-11T14:02:15.203Z",
          "start": "2026-09-10T22:10:00.000Z",
          "end": "2026-09-11T06:00:00.000Z",
          "timezone_offset": "+08:00",
          "nap": false,
          "score_state": "SCORED",
          "score": {
            "stage_summary": {
              "total_in_bed_time_milli": 28200000,
              "total_awake_time_milli": 1800000,
              "total_light_sleep_time_milli": 14400000,
              "total_slow_wave_sleep_time_milli": 5400000,
              "total_rem_sleep_time_milli": 6600000,
              "sleep_cycle_count": 5,
              "disturbance_count": 3
            },
            "sleep_needed": {
              "baseline_milli": 27000000,
              "need_from_sleep_debt_milli": 1200000,
              "need_from_recent_strain_milli": 600000,
              "need_from_recent_nap_milli": 0
            },
            "respiratory_rate": 14.2,
            "sleep_performance_percentage": 92,
            "sleep_consistency_percentage": 78,
            "sleep_efficiency_percentage": 93.6
          }
        },
        {
          "id": "11111111-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T15:00:00.000Z",
          "updated_at": "2026-09-11T15:00:00.000Z",
          "start": "2026-09-11T13:00:00.000Z",
          "end": "2026-09-11T13:35:00.000Z",
          "timezone_offset": "+08:00",
          "nap": true,
          "score_state": "SCORED",
          "score": {
            "stage_summary": {
              "total_in_bed_time_milli": 2100000,
              "total_awake_time_milli": 300000,
              "total_light_sleep_time_milli": 1500000,
              "total_slow_wave_sleep_time_milli": 300000,
              "total_rem_sleep_time_milli": 0,
              "sleep_cycle_count": 1,
              "disturbance_count": 0
            },
            "respiratory_rate": 13.8,
            "sleep_performance_percentage": 20,
            "sleep_efficiency_percentage": 85.7
          }
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// `/v2/activity/workout` 的一页。第一条是官方文档（developer.whoop.com/api，Workout v2，2026-09-24 读）的样例原样
    ///（含 `v1_id`、`sport_id`、距离与爬升）；第二条是还没打分的锻炼：`PENDING_SCORE`、没有 `score` 对象（按周期、睡眠的惯例推的形状，
    /// 待实机核对）；第三条缺 `updated_at` 与 `timezone_offset`（容错：版本戳退到 `created_at`）。带下一页游标。
    static let workoutPage = Data("""
    {
      "records": [
        {
          "id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
          "v1_id": 1043,
          "user_id": 9012,
          "created_at": "2022-04-24T11:25:44.774Z",
          "updated_at": "2022-04-24T14:25:44.774Z",
          "start": "2022-04-24T02:25:44.774Z",
          "end": "2022-04-24T10:25:44.774Z",
          "timezone_offset": "-05:00",
          "sport_name": "running",
          "score_state": "SCORED",
          "score": {
            "strain": 8.2463,
            "average_heart_rate": 123,
            "max_heart_rate": 146,
            "kilojoule": 1569.34033203125,
            "percent_recorded": 100,
            "distance_meter": 1772.77035916,
            "altitude_gain_meter": 46.64384460449,
            "altitude_change_meter": -0.781372010707855,
            "zone_durations": {
              "zone_zero_milli": 300000,
              "zone_one_milli": 600000,
              "zone_two_milli": 900000,
              "zone_three_milli": 900000,
              "zone_four_milli": 600000,
              "zone_five_milli": 300000
            }
          },
          "sport_id": 1
        },
        {
          "id": "0b3c6a15-0000-4000-8000-000000000002",
          "v1_id": 1044,
          "user_id": 9012,
          "created_at": "2022-04-25T12:00:00.000Z",
          "updated_at": "2022-04-25T12:00:00.000Z",
          "start": "2022-04-25T11:00:00.000Z",
          "end": "2022-04-25T11:40:00.000Z",
          "timezone_offset": "+08:00",
          "sport_name": "functional-fitness",
          "score_state": "PENDING_SCORE",
          "sport_id": 71
        },
        {
          "id": "0b3c6a15-0000-4000-8000-000000000003",
          "user_id": 9012,
          "created_at": "2022-04-26T09:00:00.000Z",
          "start": "2022-04-26T08:00:00.000Z",
          "end": "2022-04-26T08:30:00.000Z",
          "sport_name": "walking",
          "score_state": "SCORED",
          "score": {
            "strain": 4.1,
            "average_heart_rate": 101,
            "max_heart_rate": 118,
            "kilojoule": 480.5,
            "percent_recorded": 97,
            "zone_durations": {
              "zone_zero_milli": 60000,
              "zone_one_milli": 1500000,
              "zone_two_milli": 240000
            }
          }
        }
      ],
      "next_token": "MTIzOjEyMzEyMw"
    }
    """.utf8)

    /// 清晨触发结算时 `/v2/cycle?limit=2` 的两条：一条已闭合（93850，有 `end`），
    /// 一条进行中（93851，无 `end`，`start` 最大）。规格 4.3：要结算的是进行中的那条。
    /// 测试只依赖「93851 的 `start` 最大且无 `end`」；时间戳为示意（仍是阶段 1 的整点形状，
    /// 不代表 WHOOP 模型下的入睡时刻），实机形状待 `docs/field-validation.md` 第 0 项回填后再改。
    /// 这一版按**降序**排列（进行中的在前）。
    static let morningCyclePageDescending = Data("""
    {
      "records": [
        {
          "id": 93851,
          "user_id": 10129,
          "created_at": "2026-09-13T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "PENDING_SCORE"
        },
        {
          "id": 93850,
          "user_id": 10129,
          "created_at": "2026-09-12T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-12T07:00:00.000Z",
          "end": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 13.1, "kilojoule": 8000.0, "average_heart_rate": 66, "max_heart_rate": 168 }
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// 同样两条记录，**升序**排列（已闭合的在前）。挑选逻辑必须与排列顺序无关。
    static let morningCyclePageAscending = Data("""
    {
      "records": [
        {
          "id": 93850,
          "user_id": 10129,
          "created_at": "2026-09-12T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-12T07:00:00.000Z",
          "end": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 13.1, "kilojoule": 8000.0, "average_heart_rate": 66, "max_heart_rate": 168 }
        },
        {
          "id": 93851,
          "user_id": 10129,
          "created_at": "2026-09-13T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "PENDING_SCORE"
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// 两条都已闭合（WHOOP 尚未开出新周期时的形状）。
    /// 此时必须挑 `start` 最大的 93850，而不是数组里的第一条或最后一条。
    static let twoClosedCyclePageDescending = Data("""
    {
      "records": [
        {
          "id": 93850,
          "user_id": 10129,
          "created_at": "2026-09-12T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-12T07:00:00.000Z",
          "end": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 13.1, "kilojoule": 8000.0, "average_heart_rate": 66, "max_heart_rate": 168 }
        },
        {
          "id": 93849,
          "user_id": 10129,
          "created_at": "2026-09-11T07:00:30.000Z",
          "updated_at": "2026-09-12T07:00:30.000Z",
          "start": "2026-09-11T07:00:00.000Z",
          "end": "2026-09-12T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 9.8, "kilojoule": 7100.0, "average_heart_rate": 62, "max_heart_rate": 160 }
        }
      ],
      "next_token": null
    }
    """.utf8)

    static let twoClosedCyclePageAscending = Data("""
    {
      "records": [
        {
          "id": 93849,
          "user_id": 10129,
          "created_at": "2026-09-11T07:00:30.000Z",
          "updated_at": "2026-09-12T07:00:30.000Z",
          "start": "2026-09-11T07:00:00.000Z",
          "end": "2026-09-12T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 9.8, "kilojoule": 7100.0, "average_heart_rate": 62, "max_heart_rate": 160 }
        },
        {
          "id": 93850,
          "user_id": 10129,
          "created_at": "2026-09-12T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-12T07:00:00.000Z",
          "end": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": { "strain": 13.1, "kilojoule": 8000.0, "average_heart_rate": 66, "max_heart_rate": 168 }
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// 两条都还没闭合（首次授权后回填尚未完成之类）。挑选不看开闭，仍取 `start` 最大的 93852。
    static let allOpenCyclePage = Data("""
    {
      "records": [
        {
          "id": 93852,
          "user_id": 10129,
          "created_at": "2026-09-13T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-13T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "PENDING_SCORE"
        },
        {
          "id": 93853,
          "user_id": 10129,
          "created_at": "2026-09-13T07:00:30.000Z",
          "updated_at": "2026-09-13T07:00:30.000Z",
          "start": "2026-09-12T07:00:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "PENDING_SCORE"
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// 一条周期都没有（账号刚建、尚未同步）。
    static let emptyCyclePage = Data("""
    {
      "records": [],
      "next_token": null
    }
    """.utf8)

    /// `/v2/recovery` 集合接口的一页（规格 11.3 回填按时间范围拉 recovery）：一条 SCORED、一条 PENDING，还有下一页。
    static let recoveryPage = Data("""
    {
      "records": [
        {
          "cycle_id": 93845,
          "sleep_id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T14:02:15.203Z",
          "updated_at": "2026-09-11T14:02:15.203Z",
          "score_state": "SCORED",
          "score": {
            "user_calibrating": false,
            "recovery_score": 44,
            "resting_heart_rate": 52,
            "hrv_rmssd_milli": 61.5,
            "spo2_percentage": 96.3,
            "skin_temp_celsius": 33.2
          }
        },
        {
          "cycle_id": 93847,
          "sleep_id": "bbbbbbbb-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-13T14:02:15.203Z",
          "updated_at": "2026-09-13T14:02:15.203Z",
          "score_state": "PENDING_SCORE"
        }
      ],
      "next_token": "R2"
    }
    """.utf8)

    /// 两页数据，用来验证分页跟随。
    static let cyclePageOne = Data("""
    {
      "records": [
        {
          "id": 1,
          "user_id": 10129,
          "created_at": "2026-09-01T06:00:00.000Z",
          "updated_at": "2026-09-01T06:00:00.000Z",
          "start": "2026-09-01T06:00:00.000Z",
          "end": "2026-09-02T06:00:00.000Z",
          "timezone_offset": "+00:00",
          "score_state": "SCORED",
          "score": { "strain": 10.0, "kilojoule": 1.0, "average_heart_rate": 60, "max_heart_rate": 150 }
        }
      ],
      "next_token": "PAGE2"
    }
    """.utf8)

    static let cyclePageTwo = Data("""
    {
      "records": [
        {
          "id": 2,
          "user_id": 10129,
          "created_at": "2026-09-02T06:00:00.000Z",
          "updated_at": "2026-09-02T06:00:00.000Z",
          "start": "2026-09-02T06:00:00.000Z",
          "end": "2026-09-03T06:00:00.000Z",
          "timezone_offset": "+00:00",
          "score_state": "SCORED",
          "score": { "strain": 11.0, "kilojoule": 1.0, "average_heart_rate": 61, "max_heart_rate": 151 }
        }
      ],
      "next_token": null
    }
    """.utf8)
}
