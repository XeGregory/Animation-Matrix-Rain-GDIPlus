unit UACMatrix;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls,
  System.Math, Winapi.GDIPAPI, Winapi.GDIPOBJ;

type
  TForm1 = class(TForm)
    PaintBox1: TPaintBox;
    Timer1: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
    procedure PaintBox1Paint(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FGdiPlusToken: ULONG_PTR;
    FCols: Integer;
    FDropPos: TArray<Integer>;
    FSpeed: TArray<Integer>;
    FLength: TArray<Integer>;
    FFont: TGPFont;
    FBrush: TGPSolidBrush;
    FHeadBrush: TGPSolidBrush;
    FFadeBrush: TGPSolidBrush;
    FFontFamily: TGPFontFamily;
    FChars: string;
    FBuffer: TBitmap;
    FColWidth: Integer;
    FRowHeight: Integer;

    procedure InitMatrix;
    procedure ResizeBuffer;
    function RandomChar: WideString;
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

{ Utility: create GDI+ color }
function GColor(A: Byte; R, G, B: Byte): TGPColor;
begin
  Result := MakeColor(A, R, G, B);
end;

procedure TForm1.FormCreate(Sender: TObject);
var
  StartupInput: TGdiplusStartupInput;
  Status: TStatus;
begin
  // GDI+ startup
  StartupInput.GdiplusVersion := 1;
  StartupInput.DebugEventCallback := nil;
  StartupInput.SuppressBackgroundThread := False;
  StartupInput.SuppressExternalCodecs := False;
  FGdiPlusToken := 0;
  Status := GdiplusStartup(FGdiPlusToken, @StartupInput, nil);
  if Status <> Ok then
    raise Exception.CreateFmt('GDI+ initialization failed (code %d)',
      [Integer(Status)]);

  FChars := 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$%&*';

  FBuffer := TBitmap.Create;
  FBuffer.PixelFormat := pf32bit;

  InitMatrix;
  Timer1.Interval := 100;
  Timer1.Enabled := True;
end;

procedure TForm1.InitMatrix;
var
  I: Integer;
  FontSize: Single;
begin
  if PaintBox1.Width > 800 then
    FontSize := 14
  else if PaintBox1.Width > 600 then
    FontSize := 13
  else
    FontSize := 12;

  FRowHeight := Round(FontSize * 1.2);
  FColWidth := FRowHeight;

  FCols := Max(1, PaintBox1.Width div FColWidth);
  SetLength(FDropPos, FCols);
  SetLength(FSpeed, FCols);
  SetLength(FLength, FCols);

  Randomize;
  for I := 0 to FCols - 1 do
  begin
    FDropPos[I] := Random(PaintBox1.Height div Max(1, FRowHeight));
    FSpeed[I] := 1 + Random(3);
    FLength[I] := 6 + Random(Max(6, (PaintBox1.Height div FRowHeight) div 2));
  end;

  FreeAndNil(FFont);
  FreeAndNil(FFontFamily);
  FreeAndNil(FBrush);
  FreeAndNil(FHeadBrush);
  FreeAndNil(FFadeBrush);

  FFontFamily := TGPFontFamily.Create('Consolas');
  FFont := TGPFont.Create(FFontFamily, FontSize, FontStyleRegular, UnitPixel);

  FBrush := TGPSolidBrush.Create(GColor(255, 0, 180, 0));
  FHeadBrush := TGPSolidBrush.Create(GColor(255, 180, 255, 180));
  FFadeBrush := TGPSolidBrush.Create(GColor(40, 0, 0, 0));

  ResizeBuffer;
end;

procedure TForm1.ResizeBuffer;
begin
  if Assigned(FBuffer) then
  begin
    FBuffer.SetSize(PaintBox1.Width, PaintBox1.Height);
    FBuffer.Canvas.Brush.Color := clBlack;
    FBuffer.Canvas.FillRect(Rect(0, 0, FBuffer.Width, FBuffer.Height));
  end;
end;

procedure TForm1.FormResize(Sender: TObject);
begin
  InitMatrix;
end;

procedure TForm1.FormDestroy(Sender: TObject);
begin
  Timer1.Enabled := False;
  FBuffer.Free;
  FBrush.Free;
  FHeadBrush.Free;
  FFadeBrush.Free;
  FFont.Free;
  FFontFamily.Free;
  if FGdiPlusToken <> 0 then
    GdiplusShutdown(FGdiPlusToken);
end;

procedure TForm1.Timer1Timer(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to FCols - 1 do
  begin
    if Random < 0.01 then
    begin
      FDropPos[I] := 0;
      FSpeed[I] := 1 + Random(4);
      FLength[I] := 6 + Random(Max(6, (PaintBox1.Height div FRowHeight) div 2));
    end
    else
      Inc(FDropPos[I], FSpeed[I]);

    if FDropPos[I] * FRowHeight > PaintBox1.Height + FLength[I] * FRowHeight
    then
      FDropPos[I] := 0;
  end;

  PaintBox1.Invalidate;
end;

function TForm1.RandomChar: WideString;
begin
  Result := WideString(FChars[1 + Random(Length(FChars))]);
end;

procedure TForm1.PaintBox1Paint(Sender: TObject);
const
  FadeAlpha = 40;
var
  bmpGraphics: TGPGraphics;
  I, Row, X, Y, J: Integer;
  S: WideString;
  Sf: TGPStringFormat;
  Layout: TGPRectF;
  HeadIndex: Integer;
  AlphaStep: Integer;
  TempBrush: TGPSolidBrush;
  A: Byte;
begin
  if (PaintBox1.Width = 0) or (PaintBox1.Height = 0) then
    Exit;

  bmpGraphics := TGPGraphics.Create(FBuffer.Canvas.Handle);
  try
    bmpGraphics.FillRectangle(FFadeBrush, 0, 0, FBuffer.Width, FBuffer.Height);

    Sf := TGPStringFormat.Create;
    try
      Sf.SetAlignment(StringAlignmentNear);
      Sf.SetLineAlignment(StringAlignmentNear);

      for I := 0 to FCols - 1 do
      begin
        X := I * FColWidth;
        Row := FDropPos[I];
        HeadIndex := Row;
        AlphaStep := 200 div Max(1, FLength[I]);

        for J := 0 to FLength[I] - 1 do
        begin
          Y := (HeadIndex - J) * FRowHeight;
          if Y < -FRowHeight then
            Break;
          if Y > FBuffer.Height then
            Continue;

          S := RandomChar;

          Layout.X := X;
          Layout.Y := Y;
          Layout.Width := FColWidth;
          Layout.Height := FRowHeight;

          if J = 0 then
          begin
            // tête brillante
            bmpGraphics.DrawString(S, Length(S), FFont, Layout, Sf, FHeadBrush);
          end
          else
          begin
            A := Byte(Max(20, 255 - J * AlphaStep));
            TempBrush := TGPSolidBrush.Create(MakeColor(A, 0, 200, 0));
            try
              bmpGraphics.DrawString(S, Length(S), FFont, Layout, Sf,
                TempBrush);
            finally
              TempBrush.Free;
            end;
          end;
        end;
      end;
    finally
      Sf.Free;
    end;
  finally
    bmpGraphics.Free;
  end;

  PaintBox1.Canvas.Draw(0, 0, FBuffer);
end;

end.
