namespace ReproKit.Test;

using ReproKit;

// A test run cannot start sessions, so the collector works in the calling session.
codeunit 98617 "Repro Test Collect Mode"
{
    EventSubscriberInstance = StaticAutomatic;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Repro Kit Collector", 'OnBeforeCollect', '', false, false)]
    local procedure DisableSessions(var UseSession: Boolean)
    begin
        UseSession := false;
    end;
}
