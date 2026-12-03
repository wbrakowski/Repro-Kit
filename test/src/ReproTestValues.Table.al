namespace ReproKit.Test;

table 98620 "Repro Test Values"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Code"; Code[20])
        {
        }
        field(2; IntegerValue; Integer)
        {
        }
        field(3; BigIntegerValue; BigInteger)
        {
        }
        field(4; DecimalValue; Decimal)
        {
        }
        field(5; BooleanValue; Boolean)
        {
        }
        field(6; DateValue; Date)
        {
        }
        field(7; TimeValue; Time)
        {
        }
        field(8; DateTimeValue; DateTime)
        {
        }
        field(9; GuidValue; Guid)
        {
        }
        field(10; TextValue; Text[250])
        {
        }
        field(11; OptionValue; Option)
        {
            OptionMembers = First,Second,Third;
        }
        field(12; EnumValue; Enum "Repro Test Line Type")
        {
        }
        field(13; DateFormulaValue; DateFormula)
        {
        }
        field(14; DurationValue; Duration)
        {
        }
        field(15; BlobValue; Blob)
        {
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }
}
