namespace ReproKit;

codeunit 98525 "Repro Kit Json"
{
    procedure GetText(Obj: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not Obj.Get(PropertyName, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    procedure GetInteger(Obj: JsonObject; PropertyName: Text): Integer
    var
        Token: JsonToken;
    begin
        if not Obj.Get(PropertyName, Token) then
            exit(0);
        if not Token.IsValue() then
            exit(0);
        exit(Token.AsValue().AsInteger());
    end;

    procedure GetBoolean(Obj: JsonObject; PropertyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not Obj.Get(PropertyName, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        exit(Token.AsValue().AsBoolean());
    end;

    procedure GetArray(Obj: JsonObject; PropertyName: Text): JsonArray
    var
        Token: JsonToken;
        Empty: JsonArray;
    begin
        if not Obj.Get(PropertyName, Token) then
            exit(Empty);
        if not Token.IsArray() then
            exit(Empty);
        exit(Token.AsArray());
    end;
}
