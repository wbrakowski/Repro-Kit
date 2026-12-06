namespace ReproKit;

codeunit 98529 "Repro Kit Log Mgt."
{
    SingleInstance = true;

    var
        Enabled: Boolean;
        Suppressed: Boolean;

    // A collection in the calling session, for example in a test, does not log.
    procedure Suppress(NewValue: Boolean)
    begin
        Suppressed := NewValue;
    end;
    // A session without a user interface logs only when it is told to.
    procedure Enable()
    begin
        Enabled := true;
    end;

    // Starts a run: the entries of the previous run are deleted.
    procedure StartRun()
    var
        ReproKitLog: Record "Repro Kit Log";
    begin
        if not IsActive() then
            exit;
        ReproKitLog.DeleteAll();
        Commit();
    end;

    // Committed per step, so the last entry shows where a crashed session stopped.
    procedure Log(TableID: Integer; Description: Text)
    var
        ReproKitLog: Record "Repro Kit Log";
    begin
        if not IsActive() then
            exit;
        ReproKitLog.Init();
        ReproKitLog."Logged At" := CurrentDateTime();
        ReproKitLog."Table ID" := TableID;
        ReproKitLog.Message := CopyStr(Description, 1, MaxStrLen(ReproKitLog.Message));
        ReproKitLog.Insert();
        Commit();
    end;

    local procedure IsActive(): Boolean
    begin
        exit((GuiAllowed() or Enabled) and not Suppressed);
    end;
}