//! A scripted 90-second session, so every part of a frame has realistic data to show.
//!
//!   0–3 s    main menu
//!   3–6 s    loading
//!   6 s      spawn at Area18 (on foot, armistice zone)
//!   20 s     enter the pilot seat of an Aurora, landed, gear down
//!   25–40 s  take off, gear up, climb and speed up; leave armistice at 32 s
//!   30 s     contract tracked (revision 1); 35 s objective done (revision 2)
//!   40–45 s  quantum drive spools and aligns to Lyria
//!   45–70 s  quantum travel with ETA and distance counting down
//!   70–75 s  cooldown, then idle
//!   82 s     leave the seat
//!
//! Contract details are sent only in the first frame of each revision, as the game does.

use sc_telemetry_proto::v1::{
    countermeasures::CountermeasureType, game_event::GameEventType,
    vehicle_annunciator::AnnunciatorState, vehicle_door_state, ActorContract, ActorCrewRole,
    ActorEnvironment, ActorFrame, ActorLocation, ActorLocomotionState, ActorOperatorMode,
    ActorState, ActorVitals, AxisFeedback, Availability, ContractDetails, ContractObjective,
    Countermeasures, EventsFrame, FeedbackAxes, ForceFeedbackFrame, FrameHeader, GameDebugInfo,
    GameEvent, GameFrame, GameState, Gauge, LocationName, NetworkStats, QuantumTravelState,
    ServerPerformance, TelemetryStreamResponse, VehicleAnnunciator,
    VehicleComponentDeploymentState as Deploy, VehicleDoorState, VehicleFlight,
    VehicleFlightInstruments, VehicleFlightSettings, VehicleFlightState, VehicleFrame,
    VehicleMasterMode, VehicleMasterModeState, VehiclePowerState, VehicleQuantumTravel,
    VehicleShields, VehicleState, VehicleThrusterBoost, VehicleType, VideoMemory, WeaponState,
    WeaponsFrame, WeaponsSettings,
};

const DURATION_S: f64 = 90.0;
/// 2026-12-18T12:00:00Z.
const START_UNIX_MS: i64 = 1_797_595_200_000;
const QT_DISTANCE_M: f64 = 4.2e9;

pub fn frames(interval_ms: u64) -> Vec<TelemetryStreamResponse> {
    let interval_ms = interval_ms.max(1);
    let count = (DURATION_S * 1000.0 / interval_ms as f64) as u64;
    let mut contract_revision_sent = 0u32;
    (0..count)
        .map(|index| {
            let t = index as f64 * interval_ms as f64 / 1000.0;
            let prev_t = t - interval_ms as f64 / 1000.0;
            frame(index, t, prev_t, interval_ms, &mut contract_revision_sent)
        })
        .collect()
}

fn crossed(t: f64, prev_t: f64, at: f64) -> bool {
    prev_t < at && t >= at
}

fn ramp(t: f64, from: f64, to: f64) -> f64 {
    ((t - from) / (to - from)).clamp(0.0, 1.0)
}

fn name(id: &str, display: &str) -> LocationName {
    LocationName { id: id.into(), display_name: display.into() }
}

fn gauge(current: f32, max: f32) -> Option<Gauge> {
    Some(Gauge { current, max })
}

fn avail(enabled: bool, active: bool) -> Option<Availability> {
    Some(Availability { enabled, active })
}

fn frame(index: u64, t: f64, prev_t: f64, interval_ms: u64, contract_sent: &mut u32) -> TelemetryStreamResponse {
    let in_game = t >= 6.0;
    let seated = (20.0..82.0).contains(&t);

    let mut events = Vec::new();
    let mut event = |at: f64, kind: GameEventType| {
        if crossed(t, prev_t, at) {
            events.push(GameEvent { r#type: kind as i32 });
        }
    };
    event(6.0, GameEventType::ActorSpawn);
    event(20.0, GameEventType::ActorEnterSeat);
    event(82.0, GameEventType::ActorLeaveSeat);

    TelemetryStreamResponse {
        header: Some(FrameHeader {
            sequence: 10_000 + index,
            game_time_unix_ms: START_UNIX_MS + (index * interval_ms) as i64,
        }),
        game: Some(game(t)),
        actor: in_game.then(|| actor(t, seated, contract_sent)),
        vehicle: seated.then(|| VehicleFrame { state: Some(vehicle(t)) }),
        weapons: seated.then(weapons),
        force_feedback: seated.then(|| force_feedback(t)),
        turret: None,
        events: (!events.is_empty()).then_some(EventsFrame { events }),
    }
}

fn game(t: f64) -> GameFrame {
    let state = if t < 3.0 {
        GameState::FrontEnd
    } else if t < 6.0 {
        GameState::Loading
    } else {
        GameState::InGame
    };
    let in_game = state == GameState::InGame;
    GameFrame {
        state: state as i32,
        menu_open: false,
        game_mode: if in_game { "SC_Default".into() } else { String::new() },
        debug: in_game.then(|| GameDebugInfo {
            fps: 58.0 + (t.sin() * 4.0) as f32,
            frame_time_ms: 17.2,
            main_thread_ms: 11.4,
            render_thread_ms: 9.8,
            gpu_ms: Some(12.1),
            vram: Some(VideoMemory { used_mb: 9_820, budget_mb: 15_872 }),
            network: Some(NetworkStats {
                ping_ms: 42.0 + (t * 0.7).sin() as f32 * 6.0,
                packet_loss_percent: 0.0,
                bits_per_second_in: 1_850_000,
                bits_per_second_out: 240_000,
            }),
            server: Some(ServerPerformance { fps: 30.0, min_frame_time_ms: 28.0, max_frame_time_ms: 41.0, hitch_count: 2 }),
            universe_time_unix_ms: 29_000_000_000_000 + (t * 1000.0) as i64,
            shard_id: Some("pub_euw1b_11218823_110".into()),
            shard_name: Some("EU-West 110".into()),
        }),
    }
}

fn actor(t: f64, seated: bool, contract_sent: &mut u32) -> ActorFrame {
    let flying = t >= 25.0 && seated;
    let hierarchy = if t < 40.0 {
        vec![name("Stanton", "Stanton"), name("ArcCorp", "ArcCorp"), name("Area18", "Area18")]
    } else if t < 72.0 {
        vec![name("Stanton", "Stanton")]
    } else {
        vec![name("Stanton", "Stanton"), name("Crusader", "Crusader"), name("Lyria", "Lyria")]
    };

    let revision = if t >= 35.0 { 2 } else if t >= 30.0 { 1 } else { 0 };
    let tracked_contract = (revision > 0).then(|| {
        let send_details = *contract_sent != revision;
        *contract_sent = revision;
        ActorContract {
            revision,
            details: send_details.then(|| ContractDetails {
                contract_id: "Delivery_Stanton_Lyria_A".into(),
                title: "Covalex: Local Delivery".into(),
                giver_name: "Covalex Shipping".into(),
                current_objective: Some(ContractObjective {
                    text: if revision == 1 { "Collect 3 boxes at Area18".into() } else { "Deliver 3/3 boxes to Lyria".into() },
                }),
                objectives_completed: revision - 1,
                objectives_total: 2,
                ends_at_unix_ms: Some(START_UNIX_MS + 45 * 60 * 1000),
            }),
        }
    });

    ActorFrame {
        vitals: Some(ActorVitals {
            health: gauge(100.0, 100.0),
            oxygen: gauge(98.0, 100.0),
            hunger: gauge(72.0 - (t * 0.05) as f32, 100.0),
            thirst: gauge(64.0 - (t * 0.07) as f32, 100.0),
            body_temperature: gauge(36.9, 42.0),
            heart_rate: 72.0 + if flying { 18.0 * ramp(t, 25.0, 35.0) as f32 } else { 0.0 } + (t * 1.3).sin() as f32 * 2.0,
            gravity: if flying { 0.0 } else { 0.98 },
            pressure: if flying { 0.0 } else { 1.0 },
            intoxication_level: 0,
        }),
        state: Some(ActorState {
            locomotion: if seated { ActorLocomotionState::Seated } else { ActorLocomotionState::OnFoot } as i32,
            crew_role: if seated { ActorCrewRole::Pilot as i32 } else { 0 },
            seat_name: if seated { "Pilot".into() } else { String::new() },
            uec_balance: 125_430,
            operator_mode: seated.then_some(
                if (40.0..75.0).contains(&t) { ActorOperatorMode::QuantumNavigation } else { ActorOperatorMode::Flight } as i32,
            ),
            location: Some(ActorLocation {
                hierarchy,
                jurisdiction: (t < 40.0 || t >= 72.0).then(|| name("Jurisdiction_ArcCorp", "ArcCorp")),
                armistice_zone: t < 32.0 || t >= 76.0,
            }),
            tracked_contract,
            crime_stat: 0,
            player_name: "TestPilot".into(),
        }),
        environment: Some(ActorEnvironment {
            external_temperature: if flying { -180.0 } else { 18.0 },
            ambient_radiation_rate: 0.0,
            breathable_atmosphere: !flying,
        }),
    }
}

fn vehicle(t: f64) -> VehicleState {
    let climb = ramp(t, 25.0, 40.0);
    let gear = if t < 26.0 {
        Deploy::Deployed
    } else if t < 28.0 {
        Deploy::Retracting
    } else if t < 76.0 {
        Deploy::Retracted
    } else if t < 78.0 {
        Deploy::Deploying
    } else {
        Deploy::Deployed
    };
    let qt_state = if t < 40.0 {
        QuantumTravelState::Idle
    } else if t < 45.0 {
        QuantumTravelState::Aligning
    } else if t < 70.0 {
        QuantumTravelState::Traveling
    } else if t < 75.0 {
        QuantumTravelState::Cooldown
    } else {
        QuantumTravelState::Idle
    };
    let travel = ramp(t, 45.0, 70.0);
    let speed = if (45.0..70.0).contains(&t) {
        0.2 * 299_792_458.0
    } else if t >= 76.0 {
        5.0 * (1.0 - ramp(t, 76.0, 80.0))
    } else {
        220.0 * climb
    };
    let near_planet = t < 40.0 || t >= 72.0;
    let boosting = (33.0..36.0).contains(&t);
    let g = 1.0 + if boosting { 3.5 } else { 0.4 * (t * 2.0).sin().abs() };

    VehicleState {
        name: "RSI Aurora Mk I MR".into(),
        class_name: "RSI_Aurora_MR".into(),
        manufacturer: "Roberts Space Industries".into(),
        r#type: VehicleType::Spaceship as i32,
        lights_enabled: t < 30.0,
        doors: Some(VehicleDoorState {
            open_state: vehicle_door_state::DoorOpenState::Closed as i32,
            lock_state: vehicle_door_state::DoorLockState::Locked as i32,
        }),
        annunciators: Some(VehicleAnnunciator {
            pwr: AnnunciatorState::Nominal as i32,
            wpn: AnnunciatorState::Nominal as i32,
            thr: AnnunciatorState::Nominal as i32,
            shld: AnnunciatorState::Nominal as i32,
            cool: AnnunciatorState::Nominal as i32,
            qdrv: if (40.0..45.0).contains(&t) { AnnunciatorState::MinorFlashing } else { AnnunciatorState::Nominal } as i32,
            radr: AnnunciatorState::Nominal as i32,
            prox: if t < 27.0 || t >= 76.0 { AnnunciatorState::MinorOn } else { AnnunciatorState::Off } as i32,
            hit: AnnunciatorState::Off as i32,
            misl: AnnunciatorState::Off as i32,
        }),
        flight: Some(VehicleFlight {
            state: Some(VehicleFlightState {
                is_landed: t < 25.0 || t >= 80.0,
                gear: Some(gear as i32),
                vtol: None,
                transformation: None,
            }),
            settings: Some(VehicleFlightSettings {
                ifcs_coupled: avail(true, true),
                ifcs_esp: avail(true, true),
                ifcs_gravity_compensation: avail(true, true),
                ifcs_g_safe: avail(true, !boosting),
                ifcs_cruise_mode: avail(true, false),
                ifcs_spacebreak_enables_boost: false,
                ifcs_speed_limiter: avail(true, t < 45.0 || t >= 70.0),
                ifcs_proximity_assist: avail(true, true),
                ifcs_proximity_assist_landing: avail(true, true),
                ifcs_stability: avail(true, true),
                ifcs_core: avail(true, true),
                advanced_hud_enabled_scm: true,
                advanced_hud_enabled_nav: true,
                advanced_hud_labels: true,
                course_prediction: false,
                ifcs_wind_compensation: avail(true, near_planet),
                ifcs_g_safe_disabled_by_boost: true,
                ifcs_command_behaviour: avail(false, false),
                flight_light_amplification: false,
            }),
            instruments: Some(VehicleFlightInstruments {
                speed: speed as f32,
                hydrogen_fuel: (1.0 - 0.25 * climb) as f32,
                quantum_fuel: Some((1.0 - 0.3 * travel) as f32),
                g_meter: Some(Gauge { current: g as f32, max: if t >= 33.0 { 4.6 } else { 1.4 } }),
                boost: Some(VehicleThrusterBoost {
                    engaged: boosting,
                    output: if boosting { 0.9 } else { 0.0 },
                    reserves: if t < 33.0 { 1.0 } else { (0.55 + 0.45 * ramp(t, 36.0, 50.0)) as f32 },
                    critical: false,
                }),
                altitude: near_planet.then(|| (1_200.0 + 18_000.0 * climb) as f32),
                radar_altitude: if near_planet { (2.5 + 17_000.0 * climb) as f32 } else { 0.0 },
                vertical_speed_indicator: if (25.0..40.0).contains(&t) { 1_100.0 } else { 0.0 },
                atmospheric_density: if near_planet { (1.2 * (1.0 - climb)) as f32 } else { 0.0 },
                heading: ((t * 6.0) % 360.0) as f32,
            }),
        }),
        power: Some(VehiclePowerState {
            powerplants: true,
            engines: true,
            weapons: t >= 32.0,
            coolers: true,
            life_support: true,
            gravity_generators: true,
            sensors: true,
            shield_generators: true,
            shield_emitters: true,
        }),
        shields: Some(VehicleShields { level: 1.0, faces: vec![1.0, 1.0] }),
        health: Some(1.0),
        master_mode: Some(VehicleMasterModeState {
            mode: if (32.0..40.0).contains(&t) { VehicleMasterMode::Scm } else { VehicleMasterMode::Navigation } as i32,
            spooled: !(32.0..33.5).contains(&t),
        }),
        quantum_travel: Some(VehicleQuantumTravel {
            state: qt_state as i32,
            spool_ratio: if t < 40.0 { 0.0 } else if t < 45.0 { ramp(t, 40.0, 43.0) as f32 } else { 1.0 },
            calibration_ratio: if t < 40.0 { 0.0 } else if t < 45.0 { ramp(t, 41.0, 45.0) as f32 } else { 1.0 },
            destination: (40.0..70.0).contains(&t).then(|| name("Lyria", "Lyria")),
            eta_seconds: (45.0..70.0).contains(&t).then(|| (70.0 - t) as f32),
            remaining_distance_m: (45.0..70.0).contains(&t).then(|| QT_DISTANCE_M * (1.0 - travel)),
        }),
    }
}

fn weapons() -> WeaponsFrame {
    let weapon = |name: &str| WeaponState {
        name: name.into(),
        is_powered: true,
        ready_to_fire: true,
        contained_in_preset: true,
    };
    WeaponsFrame {
        settings: Some(WeaponsSettings {
            fallback_convergence_distance: true,
            magnified_ui: false,
            precision_lines: true,
            staggered_fire: false,
            use_lag_pips: true,
            use_single_pips: false,
            use_fading_pips: true,
            gimbals_locked: false,
        }),
        preset_index: 0,
        preset_name: "All Weapons".into(),
        weapons: vec![weapon("CF-117 Bulldog Repeater"), weapon("CF-117 Bulldog Repeater")],
        countermeasures: vec![
            Countermeasures { r#type: CountermeasureType::Decoy as i32, amount: 12 },
            Countermeasures { r#type: CountermeasureType::Noise as i32, amount: 4 },
        ],
    }
}

fn force_feedback(t: f64) -> ForceFeedbackFrame {
    let axis = |r: f64| Some(AxisFeedback { resistance: r as f32, damping: (r * 0.5) as f32 });
    let level = 0.15 + 0.1 * (t * 3.0).sin().abs();
    ForceFeedbackFrame {
        angular: Some(FeedbackAxes { x: axis(level), y: axis(level * 0.8), z: axis(level * 0.6) }),
        linear: Some(FeedbackAxes { x: axis(0.05), y: axis(level), z: axis(0.05) }),
        gunfire: 0.0,
        stick_shaker: if (33.0..36.0).contains(&t) { 0.4 } else { 0.0 },
    }
}
