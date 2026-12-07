namespace ReproKit;

using System.Security.Encryption;

codeunit 98543 "Repro Kit Anonymizer"
{
    Access = Internal;

    var
        CryptographyManagement: Codeunit "Cryptography Management";
        Hashes: Dictionary of [Text, Text];
        Secret: Text;
        PrefixTok: Label 'ANON-', Locked = true;
        DomainTok: Label '@example.com', Locked = true;
        HexDigitsTok: Label '0123456789ABCDEF', Locked = true;
        LettersTok: Label 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', Locked = true;

    // A new secret per file, so the replacements of two files cannot be joined.
    procedure StartRun()
    begin
        Secret := Format(CreateGuid(), 0, 4) + Format(CreateGuid(), 0, 4);
        Clear(Hashes);
    end;

    procedure Replace(Original: Text; Category: Enum "Repro Kit Field Category"; MaxLength: Integer): Text
    begin
        if (Original = '') or (Category = Category::Blob) then
            exit('');
        exit(ReplaceByCategory(Original, Category, GetHash(Original), MaxLength));
    end;

    local procedure ReplaceByCategory(Original: Text; Category: Enum "Repro Kit Field Category"; Hash: Text; MaxLength: Integer): Text
    begin
        case Category of
            Category::"E-Mail":
                if Original.Contains('@') then
                    exit(GetEMail(Original, Hash, MaxLength));
            Category::Bank:
                exit(GetShaped(Original, Hash, false));
            Category::Phone, Category::"Identity Number":
                exit(GetShaped(Original, Hash, true));
            Category::"User Name":
                exit(GetUserName(Hash, MaxLength));
        end;
        exit(GetText(Hash, StrLen(Original)));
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

    // The same address gets the same replacement in a long and in a short field. A Code field stays upper case.
    local procedure GetEMail(Original: Text; Hash: Text; MaxLength: Integer) Result: Text
    begin
        Result := LowerCase(CopyStr(Hash, 1, 8)) + DomainTok;
        if Original = UpperCase(Original) then
            Result := UpperCase(Result);
        exit(CopyStr(Result, 1, MaxLength));
    end;

    // A user name can be part of a key, so the replacement must not depend on the length of the name: short names would collide.
    // A short field has no room for the prefix: it would use up the characters that tell two users apart.
    local procedure GetUserName(Hash: Text; MaxLength: Integer): Text
    begin
        if MaxLength < StrLen(PrefixTok) + 12 then
            exit(CopyStr(Hash, 1, MaxLength));
        exit(PrefixTok + CopyStr(Hash, 1, 12));
    end;

    // Digits become digits and letters become letters, so the shape of a phone, account or identity number stays.
    local procedure GetShaped(Original: Text; Hash: Text; WithLetters: Boolean) Result: Text
    var
        Index: Integer;
        Position: Integer;
    begin
        for Index := 1 to StrLen(Original) do
            case true of
                Original[Index] in ['0' .. '9']:
                    Result += Format(GetNextValue(Hash, Position) mod 10);
                WithLetters and IsLetter(Original[Index]):
                    Result += GetLetter(GetNextValue(Hash, Position), Original[Index] in ['a' .. 'z']);
                else
                    Result += CopyStr(Original, Index, 1);
            end;
        if Result = Original then
            exit(GetText(Hash, StrLen(Original)));
    end;

    local procedure IsLetter(Character: Char): Boolean
    begin
        exit((Character in ['A' .. 'Z', 'a' .. 'z']) or (Character > 127));
    end;

    local procedure GetLetter(Value: Integer; IsLowerCase: Boolean) Letter: Text
    begin
        Letter := CopyStr(LettersTok, (Value mod StrLen(LettersTok)) + 1, 1);
        if IsLowerCase then
            Letter := LowerCase(Letter);
    end;

    // Two hex digits of the hash, read in a circle.
    local procedure GetNextValue(Hash: Text; var Position: Integer) Value: Integer
    begin
        Value := 16 * GetHexValue(Hash, Position) + GetHexValue(Hash, Position + 1);
        Position += 2;
    end;

    local procedure GetHexValue(Hash: Text; Position: Integer): Integer
    begin
        exit(StrPos(HexDigitsTok, CopyStr(Hash, (Position mod StrLen(Hash)) + 1, 1)) - 1);
    end;
}
