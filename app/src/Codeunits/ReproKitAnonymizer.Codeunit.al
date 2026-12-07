namespace ReproKit;

using System.Security.Encryption;

codeunit 98543 "Repro Kit Anonymizer"
{
    var
        CryptographyManagement: Codeunit "Cryptography Management";
        Hashes: Dictionary of [Text, Text];
        Secret: Text;
        PrefixTok: Label 'ANON-', Locked = true;
        DomainTok: Label '@example.com', Locked = true;
        HexDigitsTok: Label '0123456789ABCDEF', Locked = true;

    // A new secret per file, so the replacements of two files cannot be joined.
    procedure StartRun()
    begin
        Secret := Format(CreateGuid(), 0, 4) + Format(CreateGuid(), 0, 4);
        Clear(Hashes);
    end;

    procedure Replace(Original: Text; Category: Enum "Repro Kit Field Category"; MaxLength: Integer): Text
    begin
        if Original = '' then
            exit('');
        case Category of
            Category::"E-Mail":
                if Original.Contains('@') then
                    exit(GetEMail(GetHash(Original), MaxLength));
            Category::Phone, Category::Bank, Category::"Identity Number":
                exit(GetDigits(Original, GetHash(Original)));
        end;
        exit(GetText(GetHash(Original), StrLen(Original)));
    end;

    local procedure GetHash(Original: Text) Hash: Text
    var
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
        HashKey: Text;
    begin
        if Secret = '' then
            StartRun();
        HashKey := UpperCase(Original);
        if Hashes.Get(HashKey, Hash) then
            exit;
        Hash := UpperCase(CryptographyManagement.GenerateHash(Secret + HashKey, HashAlgorithmType::SHA256));
        Hashes.Add(HashKey, Hash);
    end;

    local procedure GetText(Hash: Text; Length: Integer) Result: Text
    begin
        if Length < StrLen(PrefixTok) + 4 then
            exit(CopyStr(Hash, 1, Length));
        Result := PrefixTok;
        while StrLen(Result) < Length do
            Result += Hash;
        exit(CopyStr(Result, 1, Length));
    end;

    local procedure GetEMail(Hash: Text; MaxLength: Integer): Text
    var
        LocalPartLength: Integer;
    begin
        LocalPartLength := MaxLength - StrLen(DomainTok);
        if LocalPartLength > 16 then
            LocalPartLength := 16;
        if LocalPartLength < 4 then
            exit(LowerCase(CopyStr(Hash, 1, MaxLength)));
        exit(LowerCase(CopyStr(Hash, 1, LocalPartLength)) + DomainTok);
    end;

    // Only the digits change, so the shape of a phone or account number stays.
    local procedure GetDigits(Original: Text; Hash: Text) Result: Text
    var
        Index: Integer;
        DigitIndex: Integer;
        HexValue: Integer;
    begin
        for Index := 1 to StrLen(Original) do
            if Original[Index] in ['0' .. '9'] then begin
                HexValue := StrPos(HexDigitsTok, CopyStr(Hash, (DigitIndex mod StrLen(Hash)) + 1, 1)) - 1;
                Result += Format(HexValue mod 10);
                DigitIndex += 1;
            end else
                Result += CopyStr(Original, Index, 1);
    end;
}
