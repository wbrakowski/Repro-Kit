namespace ReproKit;

// Run by the collect worker with Codeunit.Run, because a TryFunction does not allow Commit.
codeunit 98536 "Repro Kit Collect Runner"
{
    TableNo = "Repro Kit";

    trigger OnRun()
    var
        Collector: Codeunit "Repro Kit Collector";
    begin
        Collector.RunInBackground(Rec);
    end;
}
