import ZieleCore

extension PlanError {
    /// German copy for alerts.
    var message: String {
        switch self {
        case .mainRequired: "Ein Hauptziel fehlt."
        case .tooManySecondary: "Höchstens zwei Ziele."
        case .tooManyTodos: "Höchstens vier To-dos."
        case .notEditable: "Dieser Tag liegt außerhalb der aktuellen Woche und kann nicht mehr geändert werden."
        }
    }
}
