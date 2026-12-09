import Foundation
import LocalLMLabSDKCore
import FoundationModels

extension AddCalendarEventTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension UpdateCalendarEventTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension DeleteCalendarEventTool: ImpactRatedTool {
    public var impact: ToolImpact { .destructive }
}

extension GetUpcomingRemindersTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}

extension AddReminderTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension UpdateReminderTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension DeleteReminderTool: ImpactRatedTool {
    public var impact: ToolImpact { .destructive }
}

extension SearchContactsTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}

extension ListContactsTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}

extension GetCurrentLocationTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}

extension AddContactTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension UpdateContactTool: ImpactRatedTool {
    public var impact: ToolImpact { .mutate }
}

extension DeleteContactTool: ImpactRatedTool {
    public var impact: ToolImpact { .destructive }
}

extension ClockTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}

extension WeatherTool: ImpactRatedTool {
    public var impact: ToolImpact { .read }
}
