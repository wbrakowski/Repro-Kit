namespace ReproKit.Test;

table 98622 "Repro Test Person"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "No."; Code[20])
        {
        }
        field(2; Name; Text[100])
        {
        }
        field(3; Address; Text[100])
        {
        }
        field(4; "E-Mail"; Text[80])
        {
        }
        field(5; "Phone No."; Text[30])
        {
        }
        field(6; IBAN; Code[50])
        {
        }
        field(7; "Header Code"; Code[20])
        {
            TableRelation = "Repro Test Header";
        }
        field(8; "ABC E-MailXYZ"; Text[80])
        {
        }
        field(9; Notes; Blob)
        {
        }
        field(10; "Search Name"; Code[100])
        {
        }
        field(11; "VAT Representative"; Text[50])
        {
        }
    }

    keys
    {
        key(PK; "No.")
        {
            Clustered = true;
        }
    }
}

table 98623 "Repro Test Person Doc"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "No."; Code[20])
        {
        }
        field(2; "Person No."; Code[20])
        {
            TableRelation = "Repro Test Person";
        }
        field(3; "Bill-to Name"; Text[100])
        {
        }
        field(4; "E-Mail"; Text[80])
        {
        }
        field(5; "Named Code"; Code[20])
        {
            TableRelation = "Repro Test Named";
        }
        field(6; Description; Text[100])
        {
        }
        field(7; "Person Name"; Text[100])
        {
            TableRelation = "Repro Test Person".Name;
            ValidateTableRelation = false;
        }
        field(8; "Layout Name"; Text[50])
        {
        }
    }

    keys
    {
        key(PK; "No.")
        {
            Clustered = true;
        }
    }
}

table 98624 "Repro Test Named"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Code"; Code[20])
        {
        }
        field(2; Name; Text[50])
        {
        }
        field(3; "Customer Name"; Text[50])
        {
        }
        field(4; "Contact No."; Code[20])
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
