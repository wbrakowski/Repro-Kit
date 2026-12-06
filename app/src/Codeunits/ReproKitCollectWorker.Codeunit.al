namespace ReproKit;

// Collects in a session of its own, so that the web client session only waits.
codeunit 98535 "Repro Kit Collect Worker"
{
    TableNo = "Repro Kit";

    trigger OnRun()
    var
        Run: Record "Repro Kit Run";
    begin
        Run.Get(Rec.Code);
        if not Codeunit.Run(Codeunit::"Repro Kit Collect Runner", Rec) then begin
            Run.Failed := true;
            Run."Error Text" := CopyStr(GetLastErrorText() + ' ' + GetLastErrorCallStack(), 1, MaxStrLen(Run."Error Text"));
        end;
        Run.Finished := true;
        Run.Modify();
        Commit();
    end;
}