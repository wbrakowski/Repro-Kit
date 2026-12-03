namespace ReproKit;

using System.Text;
using System.Utilities;

codeunit 98517 "Repro Kit Value Converter"
{
    // Culture-invariant text form of a field value for the kit file.
    procedure ToText(FieldRef: FieldRef): Text
    var
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        InStr: InStream;
    begin
        case FieldRef.Type() of
            FieldType::Blob:
                begin
                    FieldRef.CalcField();
                    TempBlob.FromFieldRef(FieldRef);
                    if not TempBlob.HasValue() then
                        exit('');
                    TempBlob.CreateInStream(InStr);
                    exit(Base64Convert.ToBase64(InStr));
                end;
            FieldType::Option:
                exit(Format(FieldRef.Value(), 0, 2));
        end;
        exit(Format(FieldRef.Value(), 0, 9));
    end;

    procedure FromText(var FieldRef: FieldRef; Value: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        OutStr: OutStream;
        OrdinalValue: Integer;
    begin
        case FieldRef.Type() of
            FieldType::Blob:
                begin
                    if Value = '' then
                        exit;
                    TempBlob.CreateOutStream(OutStr);
                    Base64Convert.FromBase64(Value, OutStr);
                    TempBlob.ToFieldRef(FieldRef);
                end;
            FieldType::Option:
                begin
                    Evaluate(OrdinalValue, Value);
                    FieldRef.Value := OrdinalValue;
                end;
            else
                Evaluate(FieldRef, Value, 9);
        end;
    end;
}
