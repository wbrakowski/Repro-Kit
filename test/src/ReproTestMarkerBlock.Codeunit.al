namespace ReproKit.Test;

using ReproKit;

// Bound by a test to make the marker of a new company fail.
codeunit 98638 "Repro Test Marker Block"
{
    EventSubscriberInstance = Manual;

    var
        RefusedTok: Label 'The test refuses the marker.', Locked = true;

    [EventSubscriber(ObjectType::Table, Database::"Repro Company Marker", 'OnBeforeInsertEvent', '', false, false)]
    local procedure RefuseMarker()
    begin
        Error(RefusedTok);
    end;
}
