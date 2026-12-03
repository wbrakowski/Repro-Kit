namespace ReproKit.Test;

using ReproKit;
using System.TestLibraries.Utilities;

codeunit 98614 "Repro Value Converter Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    [Test]
    procedure ValuesSurviveTheRoundTrip()
    var
        Source: Record "Repro Test Values" temporary;
        Target: Record "Repro Test Values" temporary;
    begin
        FillSource(Source, 'ÄÖÜ ß "quote" <tag> & more');

        RoundTrip(Source, Target);

        Assert.AreEqual(Source.IntegerValue, Target.IntegerValue, 'Integer');
        Assert.AreEqual(Source.BigIntegerValue, Target.BigIntegerValue, 'BigInteger');
        Assert.AreEqual(Source.DecimalValue, Target.DecimalValue, 'Decimal');
        Assert.AreEqual(Source.BooleanValue, Target.BooleanValue, 'Boolean');
        Assert.AreEqual(Source.DateValue, Target.DateValue, 'Date');
        Assert.AreEqual(Source.TimeValue, Target.TimeValue, 'Time');
        Assert.AreEqual(Source.DateTimeValue, Target.DateTimeValue, 'DateTime');
        Assert.AreEqual(Source.GuidValue, Target.GuidValue, 'Guid');
        Assert.AreEqual(Source.TextValue, Target.TextValue, 'Text');
        Assert.AreEqual(Source.OptionValue, Target.OptionValue, 'Option');
        Assert.AreEqual(Source.EnumValue, Target.EnumValue, 'Enum');
        Assert.AreEqual(Format(Source.DateFormulaValue, 0, 9), Format(Target.DateFormulaValue, 0, 9), 'DateFormula');
        Assert.AreEqual(Source.DurationValue, Target.DurationValue, 'Duration');
        Assert.AreEqual(ReadBlob(Source), ReadBlob(Target), 'Blob');
    end;

    [Test]
    procedure TextDoesNotDependOnTheSessionLanguage()
    var
        Source: Record "Repro Test Values" temporary;
        Converter: Codeunit "Repro Kit Value Converter";
        SourceRef: RecordRef;
        German: List of [Text];
        English: List of [Text];
        FieldNo: Integer;
        OldLanguage: Integer;
    begin
        FillSource(Source, 'Text');
        SourceRef.GetTable(Source);
        OldLanguage := GlobalLanguage();

        GlobalLanguage(1031);
        for FieldNo := 2 to 15 do
            German.Add(Converter.ToText(SourceRef.Field(FieldNo)));
        GlobalLanguage(1033);
        for FieldNo := 2 to 15 do
            English.Add(Converter.ToText(SourceRef.Field(FieldNo)));
        GlobalLanguage(OldLanguage);

        for FieldNo := 1 to German.Count() do
            Assert.AreEqual(German.Get(FieldNo), English.Get(FieldNo), StrSubstNo('Field %1 differs between languages.', FieldNo + 1));
    end;

    [Test]
    procedure LargeBlobSurvives()
    var
        Source: Record "Repro Test Values" temporary;
        Target: Record "Repro Test Values" temporary;
        OutStr: OutStream;
        Block: Text;
        i: Integer;
    begin
        Block := PadStr('', 1024, 'x');
        Source.Code := 'BIG';
        Source.BlobValue.CreateOutStream(OutStr);
        for i := 1 to 1024 do
            OutStr.WriteText(Block);
        Source.Insert(false);

        RoundTrip(Source, Target);

        Assert.AreEqual(1024 * 1024, StrLen(ReadBlob(Target)), 'The blob lost data.');
    end;

    [Test]
    procedure EmptyValuesSurvive()
    var
        Source: Record "Repro Test Values" temporary;
        Target: Record "Repro Test Values" temporary;
    begin
        Source.Code := 'EMPTY';
        Source.Insert(false);

        RoundTrip(Source, Target);

        Assert.AreEqual(0D, Target.DateValue, 'Date');
        Assert.AreEqual(0DT, Target.DateTimeValue, 'DateTime');
        Assert.AreEqual('', Target.TextValue, 'Text');
        Assert.AreEqual('', ReadBlob(Target), 'Blob');
    end;

    local procedure FillSource(var Source: Record "Repro Test Values" temporary; TextValue: Text)
    var
        OutStr: OutStream;
    begin
        Source.Init();
        Source.Code := 'SRC';
        Source.IntegerValue := -123456;
        Source.BigIntegerValue := 9876543210L;
        Source.DecimalValue := 1234.56789;
        Source.BooleanValue := true;
        Source.DateValue := DMY2Date(31, 12, 2026);
        Source.TimeValue := 143015.123T;
        Source.DateTimeValue := CreateDateTime(DMY2Date(1, 2, 2026), 235959.5T);
        Source.GuidValue := CreateGuid();
        Source.TextValue := CopyStr(TextValue, 1, MaxStrLen(Source.TextValue));
        Source.OptionValue := Source.OptionValue::Third;
        Source.EnumValue := Source.EnumValue::Other;
        Evaluate(Source.DateFormulaValue, '<-1M+CM>');
        Source.DurationValue := 90061001;
        Source.BlobValue.CreateOutStream(OutStr);
        OutStr.WriteText('Blob äöü € text');
        Source.Insert(false);
    end;

    local procedure RoundTrip(var Source: Record "Repro Test Values" temporary; var Target: Record "Repro Test Values" temporary)
    var
        Converter: Codeunit "Repro Kit Value Converter";
        SourceRef: RecordRef;
        TargetRef: RecordRef;
        TargetField: FieldRef;
        FieldNo: Integer;
    begin
        SourceRef.GetTable(Source);
        Target.Init();
        TargetRef.GetTable(Target);
        for FieldNo := 1 to 15 do begin
            TargetField := TargetRef.Field(FieldNo);
            Converter.FromText(TargetField, Converter.ToText(SourceRef.Field(FieldNo)));
        end;
        TargetRef.SetTable(Target);
        Target.Insert(false);
    end;

    local procedure ReadBlob(var Values: Record "Repro Test Values" temporary): Text
    var
        InStr: InStream;
        Result: Text;
    begin
        Values.CalcFields(BlobValue);
        if not Values.BlobValue.HasValue() then
            exit('');
        Values.BlobValue.CreateInStream(InStr);
        InStr.ReadText(Result);
        exit(Result);
    end;
}
