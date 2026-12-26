import Foundation

struct RobotStatus: Decodable, Equatable {
    let robot: String?
    let workingStatus: String?
    let batteryLevel: Double?
    let cleanTimeSeconds: Double?
    let cleanAreaSquareMeters: Double?
    let fresh: Bool?
    let observedAt: Double?
    let serverTime: Double?
    let error: String?
    let accessory: String?
    let fanSetting: RobotLevel?
    let water: RobotWater?
    let wifi: RobotWiFi?
    let capabilities: RobotCapabilities?
    let optionsEditable: Bool?
    let yMop: Bool?
    let dnd: Bool?
    let mapResetPending: Bool?
    let navigationPose: RobotPosition?

    enum CodingKeys: String, CodingKey {
        case robot
        case workingStatus = "working_status"
        case batteryLevel = "battery_level"
        case cleanTimeSeconds = "clean_time_s"
        case cleanAreaSquareMeters = "clean_area_m2"
        case fresh
        case observedAt = "observed_at"
        case serverTime = "server_time"
        case error
        case accessory
        case fanSetting = "fan_setting"
        case water
        case wifi
        case capabilities
        case optionsEditable = "options_editable"
        case yMop = "y_mop"
        case dnd
        case mapResetPending = "map_reset_pending"
        case navigationPose = "navigation_pose"
    }

    var displayState: (title: String, subtitle: String, symbol: String, colorName: String) {
        switch workingStatus ?? "unknown" {
        case "charging", "PileCharging", "DirCharging":
            return ("An der Ladestation", "Der Roboter ist bereit für den nächsten Lauf.", "battery.100percent", "success")
        case "cleaning", "AutoClean", "SpotClean":
            return ("Reinigt", "Die Reinigung läuft.", "sparkles", "accent")
        case "PlanningRect", "SelectClean":
            return ("Reinigung läuft", "Der Roboter bearbeitet den ausgewählten Bereich.", "square.dashed", "accent")
        case "paused", "Pause":
            return ("Pausiert", "Du kannst die Reinigung fortsetzen.", "pause.fill", "warning")
        case "returning", "BackCharging":
            return ("Fährt zur Station", "Der Roboter sucht seine Ladestation.", "house.fill", "info")
        case "Hibernating":
            return ("Schlafmodus", "Der Roboter ruht.", "moon.fill", "secondary")
        case "idle", "Standby", "CleanDone":
            return ("Bereit", "Der Roboter wartet auf einen Befehl.", "checkmark.circle.fill", "success")
        default:
            return (workingStatus ?? "Status unbekannt", "Warte auf eine aktuelle Rückmeldung.", "questionmark.circle", "secondary")
        }
    }

    var isPaused: Bool { ["paused", "Pause"].contains(workingStatus ?? "") }
    var isMopping: Bool { accessory == "water_tank" }
    var hasReportedError: Bool { error.map { !$0.isEmpty && $0 != "NoError" } ?? false }
}

struct RobotLevel: Decodable, Equatable {
    let level: Int?
    enum CodingKeys: String, CodingKey { case level }
}

struct RobotWater: Decodable, Equatable {
    let level: Int?
    let name: String?
}

struct RobotWiFi: Decodable, Equatable {
    let available: Bool?
    let signalDBM: Double?
    enum CodingKeys: String, CodingKey {
        case available
        case signalDBM = "signal_dbm"
    }
}

struct RobotCapabilities: Decodable, Equatable {
    let basicControl: Bool?
    let areaClean: Bool?
    let mapEdit: Bool?
    let goTo: Bool?
    enum CodingKeys: String, CodingKey {
        case basicControl = "basic_control"
        case areaClean = "area_clean"
        case mapEdit = "map_edit"
        case goTo = "goto"
    }
}

struct RobotCoordinate: Decodable, Equatable {
    let x: Double
    let y: Double
}

struct RobotPosition: Decodable, Equatable {
    let x: Double
    let y: Double
    let heading: Double?
    let kind: String?
    let mapID: String?
    let width: Int?
    let height: Int?
    let mapOrigin: [Double]?
    let frame: String?
    let cacheReadAt: Double?
    let resolutionMeters: Double?

    enum CodingKeys: String, CodingKey {
        case x, y, heading, kind, width, height, frame
        case mapID = "map_id"
        case mapOrigin = "map_origin"
        case cacheReadAt = "cache_read_at"
        case resolutionMeters = "resolution_m"
    }
}

struct RobotZone: Decodable, Equatable {
    let kind: String?
    let points: [RobotCoordinate]?
}

struct RobotMap: Decodable, Equatable {
    let available: Bool?
    let resetPending: Bool?
    let mapID: String?
    let width: Int?
    let height: Int?
    let mapOrigin: [Double]?
    let resolution: Double?
    let cells: [Int]?
    let path: [RobotCoordinate]?
    let dock: RobotCoordinate?
    let position: RobotPosition?
    let positionEstimate: RobotPosition?
    let pathEndpoint: RobotPosition?
    let zones: [RobotZone]?
    let source: String?

    enum CodingKeys: String, CodingKey {
        case available, width, height, resolution, cells, path, dock, position, zones, source
        case resetPending = "reset_pending"
        case mapID = "map_id"
        case mapOrigin = "map_origin"
        case positionEstimate = "position_estimate"
        case pathEndpoint = "path_endpoint"
    }

    var usableGrid: Bool {
        guard available == true, let width, let height, width > 0, height > 0,
              width <= 2048, height <= 2048, let cells else { return false }
        return cells.count == width * height
    }

    func bestPosition(status: RobotStatus?) -> RobotPosition? {
        guard usableGrid, resetPending != true, status?.mapResetPending != true,
              let width, let height else { return nil }
        if let position, isInside(position) { return position }
        if let positionEstimate, isInside(positionEstimate), positionEstimate.kind == "recent_path_estimate" {
            return positionEstimate
        }
        if let pathEndpoint, isInside(pathEndpoint), pathEndpoint.kind == "recorded_path_endpoint" {
            return pathEndpoint
        }
        if let pose = status?.navigationPose,
           status?.workingStatus != "Relocation",
           pose.kind == "navigation_pose_cache", pose.frame == "map_grid",
           pose.mapID == mapID, pose.width == width, pose.height == height,
           let mapOrigin, pose.mapOrigin == mapOrigin, mapOrigin.count == 2,
           let heading = pose.heading, abs(heading) <= Double.pi,
           let resolutionMeters = pose.resolutionMeters, (0.001...1).contains(resolutionMeters),
           let cacheReadAt = pose.cacheReadAt,
           let now = status?.serverTime, now >= cacheReadAt, now - cacheReadAt <= 15,
           pose.x >= 0, pose.y >= 0,
           pose.x < Double(width), pose.y < Double(height) {
            return pose
        }
        return nil
    }

    private func isInside(_ point: RobotPosition) -> Bool {
        point.x >= 0 && point.y >= 0 && point.x < Double(width ?? 0) && point.y < Double(height ?? 0)
    }
}
