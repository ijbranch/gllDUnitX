{***************************************************************************}
{                                                                           }
{           DUnitX                                                          }
{                                                                           }
{           Copyright (C) 2015 Vincent Parrett & Contributors               }
{           Modified (C) 2026 Ian Branch (GITLAK Software) - gllDUnitX fork }
{                                                                           }
{           vincent@finalbuilder.com                                        }
{           http://www.finalbuilder.com                                     }
{                                                                           }
{                                                                           }
{***************************************************************************}
{                                                                           }
{  Licensed under the Apache License, Version 2.0 (the "License");          }
{  you may not use this file except in compliance with the License.         }
{  You may obtain a copy of the License at                                  }
{                                                                           }
{      http://www.apache.org/licenses/LICENSE-2.0                           }
{                                                                           }
{  Unless required by applicable law or agreed to in writing, software      }
{  distributed under the License is distributed on an "AS IS" BASIS,        }
{  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. }
{  See the License for the specific language governing permissions and      }
{  limitations under the License.                                           }
{                                                                           }
{***************************************************************************}

unit DUnitX.Loggers.XML.NUnit;

interface

{$I DUnitX.inc}

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DUnitX.Loggers.Null;

type
{$SCOPEDENUMS ON}
  /// <summary>The NUnit result file format <c>TDUnitXXMLNUnitLogger</c> writes (upstream #604).</summary>
  TDUnitXNUnitFormat = (
    /// <summary>NUnit 2.x: a <c>test-results</c> root, the format the logger has always written; the default.</summary>
    NUnit2,
    /// <summary>NUnit 3.x: a <c>test-run</c> root, for tools that read only NUnit 3 results.</summary>
    NUnit3
  );

  /// <summary>
  ///   Logger that writes the whole run, once it has finished, as an NUnit XML results document (UTF-8 with a BOM)
  ///   to a stream, for CI servers that read NUnit results: NUnit 2.x by default, or NUnit 3.x when
  ///   <c>TDUnitXNUnitFormat.NUnit3</c> is passed to the constructor. Memory leaks are reported as failures, since
  ///   the NUnit formats have no leak outcome.
  /// </summary>
  TDUnitXXMLNUnitLogger = class(TDUnitXNullLogger)
  private
    /// <summary>The stream the XML is written to.</summary>
    FOutputStream : TStream;
    /// <summary>True when the logger owns <c>FOutputStream</c> and frees it on destruction.</summary>
    FOwnsStream : boolean;
    /// <summary>The current indent of written lines, in spaces.</summary>
    FIndent : integer;
    /// <summary>Invariant number formatting (<c>.</c> decimal, <c>,</c> thousands) so times are valid in any locale.</summary>
    FFormatSettings : TFormatSettings;
    /// <summary>The NUnit format written, fixed at construction.</summary>
    FNUnitFormat : TDUnitXNUnitFormat;
    /// <summary>The next NUnit 3.x element id number; restarts at 1000 for each run.</summary>
    FNUnit3NextId : integer;
  protected
    /// <summary>Increases the indent of following lines by two spaces.</summary>
    procedure Indent;
    /// <summary>Decreases the indent of following lines by two spaces.</summary>
    procedure Outdent;
    /// <summary>Writes one line, at the current indent and terminated by CR LF, to the stream as UTF-8.</summary>
    /// <param name="value">The XML text of the line, already escaped.</param>
    procedure WriteXMLLine(const value : string);

    /// <summary>
    ///   Rolls up the namespace fixtures (<c>IFixtureResult.Reduce</c>), then writes the complete document in the
    ///   format chosen at construction.
    /// </summary>
    /// <param name="RunResults">The results of the whole run.</param>
    procedure OnTestingEnds(const RunResults : IRunResults); override;

    { NUnit 2.x }
    /// <summary>
    ///   Writes the NUnit 2.x document: the <c>test-results</c> root with the run's totals, an assembly
    ///   <c>test-suite</c>, and every fixture and test.
    /// </summary>
    /// <param name="RunResults">The results of the whole run, already rolled up.</param>
    procedure WriteNUnit2Results(const RunResults : IRunResults);
    /// <summary>Writes a <c>categories</c> element listing each category; writes nothing for an empty list.</summary>
    /// <param name="ACategoryList">The categories of a fixture or test.</param>
    procedure WriteCategoryNodes(const ACategoryList : TList<string>);
    /// <summary>
    ///   Writes a <c>reason</c> element holding <paramref name="AMessage"/>, as NUnit 2.x does for an ignored test and
    ///   for a passed test with a message, one level deeper than the test-case; the caller writes the closing tag.
    /// </summary>
    /// <param name="AMessage">The message to write.</param>
    procedure WriteReason(const AMessage : string);
    /// <summary>
    ///   Writes a fixture as a <c>test-suite</c> element (type <c>Fixture</c> for a real test class, <c>Namespace</c>
    ///   for a grouping node), recursing into its tests and child fixtures. A real fixture with no results is skipped.
    /// </summary>
    /// <param name="fixtureResult">The fixture's results.</param>
    procedure WriteFixtureResult(const fixtureResult : IFixtureResult);
    /// <summary>
    ///   Writes a test as a <c>test-case</c> element, with a <c>failure</c> (message and stack trace) for a failure,
    ///   error or leak, or a <c>reason</c> for an ignored test.
    /// </summary>
    /// <param name="testResult">The test's result.</param>
    procedure WriteTestResult(const testResult : ITestResult);

    { NUnit 3.x }
    /// <summary>
    ///   Writes the NUnit 3.x document: the <c>test-run</c> root with the run's counts and times, the command line,
    ///   an assembly <c>test-suite</c>, and every fixture and test.
    /// </summary>
    /// <param name="RunResults">The results of the whole run, already rolled up.</param>
    procedure WriteNUnit3Results(const RunResults : IRunResults);
    /// <summary>
    ///   Writes a fixture as a <c>test-suite</c> element (type <c>TestFixture</c> for a real test class,
    ///   <c>TestSuite</c> for a namespace), recursing into its tests and child fixtures. A fixture or namespace with
    ///   no tests anywhere below it is left out, as the NUnit 2.x output leaves it out.
    /// </summary>
    /// <param name="fixtureResult">The fixture's results.</param>
    procedure WriteNUnit3FixtureResult(const fixtureResult : IFixtureResult);
    /// <summary>
    ///   Writes a test as a <c>test-case</c> element, with its categories as properties, a <c>failure</c> for a
    ///   failure, error or leak, or a <c>reason</c> for a skipped test or a passed or warning test with a message.
    /// </summary>
    /// <param name="testResult">The test's result.</param>
    /// <param name="AClassName">The full name of the fixture the test belongs to, written as <c>classname</c>.</param>
    procedure WriteNUnit3TestResult(const testResult : ITestResult; const AClassName : string);
    /// <summary>
    ///   Writes a <c>properties</c> element with a <c>Category</c> property for each category, and a
    ///   <c>Description</c> property when there is one; writes nothing when there are neither.
    /// </summary>
    /// <param name="ACategoryList">The categories of a fixture or test.</param>
    /// <param name="ADescription">The fixture's description, or empty.</param>
    procedure WriteNUnit3Properties(const ACategoryList : TList<string>; const ADescription : string = '');
    /// <summary>
    ///   Writes an element holding the text in a CDATA section, as <c>message</c>, <c>stack-trace</c> and
    ///   <c>command-line</c> are written.
    /// </summary>
    /// <param name="AElement">The element name.</param>
    /// <param name="AText">The element's text, unescaped.</param>
    procedure WriteNUnit3CDataElement(const AElement : string; const AText : string);
    /// <summary>Writes a <c>reason</c> element holding <paramref name="AMessage"/>.</summary>
    /// <param name="AMessage">The message to write.</param>
    procedure WriteNUnit3Reason(const AMessage : string);
    /// <summary>Writes a <c>failure</c> element holding the message and the stack trace.</summary>
    /// <param name="AMessage">The failure message.</param>
    /// <param name="AStackTrace">The stack trace, or empty.</param>
    procedure WriteNUnit3Failure(const AMessage : string; const AStackTrace : string);
    /// <summary>
    ///   Writes the failure or reason NUnit 3.x puts on a suite whose children failed or had warnings; writes
    ///   nothing for any other result.
    /// </summary>
    /// <param name="ASuiteResult">The suite's NUnit 3.x result (<c>Failed</c>, <c>Warning</c>, ...).</param>
    procedure WriteNUnit3SuiteMessage(const ASuiteResult : string);
    /// <summary>Returns the next NUnit 3.x element id (<c>0-1000</c>, <c>0-1001</c>, ...).</summary>
    /// <returns>The id, unique within the document.</returns>
    function NextNUnit3Id : string;

    /// <summary>Formats text with the logger's invariant format settings rather than the user's locale.</summary>
    /// <param name="Format">A <c>Format</c> pattern.</param>
    /// <param name="Args">The arguments for the pattern.</param>
    /// <returns>The formatted text.</returns>
    function Format(const Format : string; const Args : array of const) : string;
  public
    /// <summary>Creates the logger and writes the UTF-8 BOM to the stream at once.</summary>
    /// <param name="AOutputStream">The stream to write the XML to.</param>
    /// <param name="AOwnsStream">True to free the stream when the logger is destroyed.</param>
    /// <param name="ANUnitFormat">The NUnit format to write; NUnit 2.x by default.</param>
    constructor Create(const AOutputStream : TStream; const AOwnsStream : boolean = false;
      const ANUnitFormat : TDUnitXNUnitFormat = TDUnitXNUnitFormat.NUnit2);
    /// <summary>Frees the output stream when owned.</summary>
    destructor Destroy; override;

    /// <summary>The NUnit format the logger writes, chosen at construction.</summary>
    property NUnitFormat : TDUnitXNUnitFormat read FNUnitFormat;
  end;

  /// <summary>
  ///   NUnit XML logger that writes to a file it creates (replacing any existing file) and owns.
  /// </summary>
  TDUnitXXMLNUnitFileLogger = class(TDUnitXXMLNUnitLogger)
  public
    /// <summary>
    ///   Creates the results file, and its folder when the name includes one, and starts logging to it.
    /// </summary>
    /// <param name="AFilename">
    ///   The results file; empty means <c>dunitx-results.xml</c> beside the executable. A bare file name is created in
    ///   the current folder.
    /// </param>
    /// <param name="ANUnitFormat">The NUnit format to write; NUnit 2.x by default.</param>
    /// <exception cref="EFCreateError">The file cannot be created.</exception>
    constructor Create(const AFilename : string = ''; const ANUnitFormat : TDUnitXNUnitFormat = TDUnitXNUnitFormat.NUnit2);
  end;

implementation

uses
  DUnitX.Utils.XML,
  System.DateUtils,
  System.StrUtils,
  System.TypInfo;

type
  //The test-case counts NUnit 3.x writes on a test-run and on each test-suite
  TNUnit3Counts = record
    Total : integer;
    Passed : integer;
    Failed : integer;
    Warnings : integer;
    Skipped : integer;
  end;

const
  NUNIT3_CHILD_FAILED_MESSAGE = 'One or more child tests had errors';
  NUNIT3_CHILD_WARNING_MESSAGE = 'One or more child tests had warnings';

procedure AddNUnit3Count(var ACounts : TNUnit3Counts; const AResultType : TTestResultType);
begin
  Inc(ACounts.Total);
  case AResultType of
    TTestResultType.Pass : Inc(ACounts.Passed);
    TTestResultType.Ignored : Inc(ACounts.Skipped);
    TTestResultType.Warning : Inc(ACounts.Warnings);
  else
    //Failure, Error and MemoryLeak are all failed tests to NUnit
    Inc(ACounts.Failed);
  end;
end;

//The counts of the fixture's own tests and of all its child fixtures' tests
procedure CountNUnit3Results(const AFixtureResult : IFixtureResult; var ACounts : TNUnit3Counts);
var
  testResult : ITestResult;
  child : IFixtureResult;
begin
  for testResult in AFixtureResult.TestResults do
    AddNUnit3Count(ACounts, testResult.ResultType);
  for child in AFixtureResult.Children do
    CountNUnit3Results(child, ACounts);
end;

function NUnit3SuiteResult(const ACounts : TNUnit3Counts) : string;
begin
  if ACounts.Failed > 0 then
    Result := 'Failed'
  else if ACounts.Warnings > 0 then
    Result := 'Warning'
  else if (ACounts.Total > 0) and (ACounts.Skipped = ACounts.Total) then
    Result := 'Skipped'
  else
    Result := 'Passed';
end;

function NUnit3CountAttributes(const ACounts : TNUnit3Counts) : string;
begin
  Result := System.SysUtils.Format('total="%d" passed="%d" failed="%d" warnings="%d" inconclusive="0" skipped="%d" asserts="0"',
    [ACounts.Total, ACounts.Passed, ACounts.Failed, ACounts.Warnings, ACounts.Skipped]);
end;

//NUnit 3.x writes its times in UTC, as ISO 8601
function NUnit3DateTime(const ADateTime : TDateTime) : string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', TTimeZone.Local.ToUniversalTime(ADateTime));
end;

//The start-time and end-time attributes, or none when the times were never recorded
function NUnit3TimeAttributes(const AStartTime : TDateTime; const AFinishTime : TDateTime) : string;
begin
  if (AStartTime = 0) or (AFinishTime = 0) then
    Result := ''
  else
    Result := System.SysUtils.Format('start-time="%s" end-time="%s" ', [NUnit3DateTime(AStartTime), NUnit3DateTime(AFinishTime)]);
end;

//A top level fixture's namespace is its own name, as TDUnitXTestFixture.GetFullName treats it
function JoinedFullName(const ANamespace : string; const AName : string) : string;
begin
  if (ANamespace = '') or (ANamespace = AName) then
    Result := AName
  else
    Result := ANamespace + '.' + AName;
end;

{ TDUnitXXMLNUnitLogger }

constructor TDUnitXXMLNUnitLogger.Create(const AOutputStream : TStream; const AOwnsStream : boolean = false;
  const ANUnitFormat : TDUnitXNUnitFormat = TDUnitXNUnitFormat.NUnit2);
var
  preamble : TBytes;
begin
  inherited Create;
  FFormatSettings := TFormatSettings.Create;
  FFormatSettings.ThousandSeparator := ',';
  FFormatSettings.DecimalSeparator := '.';
  FOutputStream := AOutputStream;
  FOwnsStream := AOwnsStream;
  FNUnitFormat := ANUnitFormat;

  Preamble := TEncoding.UTF8.GetPreamble;
  FOutputStream.WriteBuffer(preamble[0], Length(preamble));

end;

destructor TDUnitXXMLNUnitLogger.Destroy;
begin
  if FOwnsStream then
    FOutputStream.Free;
  inherited;
end;

function TDUnitXXMLNUnitLogger.Format(const Format : string; const Args : array of const) : string;
begin
  Result := System.SysUtils.Format(Format, Args, FFormatSettings);
end;

procedure TDUnitXXMLNUnitLogger.Indent;
begin
  Inc(FIndent, 2);
end;

procedure TDUnitXXMLNUnitLogger.OnTestingEnds(const RunResults : IRunResults);

  procedure LogFixture(const fixture : IFixtureResult; level : integer);
  var
    child : IFixtureResult;
    sLevel : string;
  begin
    sLevel := StringOfChar(' ', level * 2);
    System.WriteLn(sLevel + fixture.Fixture.NameSpace + ':' + fixture.Fixture.Name + Format(' [Tests: %d] [Children: %d] [Passed : %d]', [fixture.ResultCount,
      fixture.ChildCount, fixture.PassCount]));

    Inc(level);
    for child in fixture.Children do
    begin
      LogFixture(child, level);
    end;

  end;

var
  fixtureRes : IFixtureResult;
begin

  { first things first, rollup the namespaces.
    So, where parent fixtures have no tests, or only one child fixture, combine into a single fixture.
    }
  for fixtureRes in RunResults.FixtureResults do
  begin
    fixtureRes.Reduce;
    //    LogFixture(fixtureRes,0);
  end;

  case FNUnitFormat of
    TDUnitXNUnitFormat.NUnit3 : WriteNUnit3Results(RunResults);
  else
    WriteNUnit2Results(RunResults);
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit2Results(const RunResults : IRunResults);
var
  fixtureRes : IFixtureResult;
  sExeName : string;
  sResult : string;
  sTime : string;
  sDate : string;
  sDuration : string;
  totalTests : integer;
begin
  //NUnit reports the total without the Ignored.
  totalTests := RunResults.TestCount - RunResults.IgnoredCount;

  sExeName := ParamStr(0);
  FIndent := 0;
  sTime := FormatDateTime('hh":"nn":"ss', RunResults.StartTime);
  sDate := FormatDateTime('yyyy-MM-dd', RunResults.StartTime);
  sDuration := Format('%.3f', [RunResults.Duration.TotalSeconds]);

  WriteXMLLine('<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>');
  WriteXMLLine(Format('<test-results name="%s" total="%d" errors="%d" failures="%d" ignored="%d" inconclusive="0" not-run="%d" skipped="0" invalid="0" date="%s" time="%s">',
      [EscapeForXML(sExeName), totalTests, RunResults.ErrorCount, RunResults.FailureCount + RunResults.MemoryLeakCount, RunResults.IgnoredCount,
      RunResults.IgnoredCount, sDate, sTime])); //a leaked test is written as result="Failure"
  sExeName := ExtractFileName(sExeName);

  if RunResults.AllPassed then
    sResult := 'Success'
  else
    sResult := 'Failure';

  Indent;
  //TODO: Populate these properly.
//  WriteXMLLine('<environment nunit-version="DUnitX" clr-version="2.0.0.0" os-version="6.1.0.0" platform="Windows" cwd="" machine-name="" user="" user-domain=""  />');
  WriteXMLLine('<culture-info current-culture="en" current-uiculture="en" />');
  WriteXMLLine(Format('<test-suite type="Assembly" name="%s" executed="true" result="%s" success="%s" time="%s" asserts="0">', [EscapeForXML(sExeName), sResult,
    BoolToStr(RunResults.AllPassed, true), sDuration]));
  Indent;
  WriteXMLLine('<results>');

  Indent;
  for fixtureRes in RunResults.FixtureResults do
    WriteFixtureResult(fixtureRes);
  Outdent;
  WriteXMLLine('</results>');
  Outdent;
  WriteXMLLine('</test-suite>');
  Outdent;
  WriteXMLLine('</test-results>');

end;

procedure TDUnitXXMLNUnitLogger.Outdent;
begin
  Dec(FIndent, 2);
end;

procedure TDUnitXXMLNUnitLogger.WriteFixtureResult(const fixtureResult : IFixtureResult);
var
  sResult : string;
  sTime : string;
  sLineEnd : string;
  child : IFixtureResult;
  testResult : ITestResult;
  sExecuted : string;
  sName : string;
  sSuccess : string;
begin
  Indent;
  try
    if not fixtureResult.HasFailures then
      sResult := 'Success'
    else
      sResult := 'Failure';
    sTime := Format('%.3f', [fixtureResult.Duration.TotalSeconds]);

    sName := EscapeForXML(fixtureResult.Fixture.Name);
    sResult := EscapeForXML(sResult);
    sSuccess := EscapeForXML(BoolToStr(not fixtureResult.HasFailures, true));
    sTime := EscapeForXML(sTime);

    //its a real fixture if the class is not TObject.
    if (not fixtureResult.Fixture.TestClass.ClassNameIs('TObject')) then
    begin
      //if there were no tests then just ignore this fixture.
      if fixtureResult.ResultCount = 0 then
        exit;
      sExecuted := BoolToStr(fixtureResult.ResultCount > 0, true);
      sExecuted := EscapeForXML(sExecuted);

      WriteXMLLine(Format('<test-suite type="Fixture" name="%s" executed="%s" result="%s" success="%s" time="%s" >', [sName, sExecuted, sResult, sSuccess,
        sTime]));
      WriteCategoryNodes(fixtureResult.Fixture.Categories);
      Indent;
      WriteXMLLine('<results>');
      for testResult in fixtureResult.TestResults do
      begin
        WriteTestResult(testResult);
      end;

      for child in fixtureResult.Children do
      begin
        WriteFixtureResult(child);
      end;
      WriteXMLLine('</results>');
      Outdent;
      WriteXMLLine('</test-suite>');
    end
    else
    begin
      if fixtureResult.ChildCount = 0 then
        sLineEnd := '/';
      //It's a Namespace.

      WriteXMLLine(Format('<test-suite type="Namespace" name="%s" executed="true" result="%s" success="%s" time="%s" asserts="0" %s>', [sName, sResult,
        sSuccess, sTime, sLineEnd]));

      if fixtureResult.ChildCount > 0 then
      begin
        Indent;
        WriteXMLLine('<results>');
        Indent;
        for child in fixtureResult.Children do
        begin
          WriteFixtureResult(child);
        end;
        Outdent;
        WriteXMLLine('</results>');
        Outdent;
        WriteXMLLine('</test-suite>');
      end;
    end;
  finally
    Outdent;
  end;
end;

function ResultTypeToString(const value : TTestResultType) : string;
begin
  case value of
    TTestResultType.Pass : result := 'Success';
    TTestResultType.Failure : result := 'Failure';
    TTestResultType.Error : result := 'Error';
    TTestResultType.Ignored : result := 'Ignored';
    TTestResultType.MemoryLeak : result := 'Failure'; //NUnit xml doesn't understand memory leak
  else
    result := GetEnumName(TypeInfo(TTestResultType), Ord(value));
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteTestResult(const testResult : ITestResult);
var
  sLineEnd : string;
  sResult : string;
  sTime : string;
  sExecuted : string;
  sSuccess : string;
  sName : string;
begin
  Indent;
  try
    sTime := Format('%.3f', [testResult.Duration.TotalSeconds]);
    sResult := ResultTypeToString(testResult.ResultType);
    //A passed test is a self-closed element unless it has categories or a message to write (upstream #162).
    if (testResult.ResultType = TTestResultType.Pass) and (testResult.Test.Categories.Count = 0) and (testResult.Message = '') then
      sLineEnd := '/';
    sExecuted := BoolToStr(testResult.ResultType <> TTestResultType.Ignored, true);

    if testResult.ResultType <> TTestResultType.Ignored then
      sSuccess := Format('success="%s"', [EscapeForXML(BoolToStr(testResult.ResultType = TTestResultType.Pass, true))])
    else
      sSuccess := '';

    sName := EscapeForXML(testResult.Test.Name);
    sExecuted := EscapeForXML(sExecuted);
    sResult := EscapeForXML(sResult);
    sTime := EscapeForXML(sTime);

    WriteXMLLine(Format('<test-case name="%s" executed="%s" result="%s" %s time="%s" asserts="0" %s>', [sName, sExecuted, sResult, sSuccess, sTime,
      sLineEnd]));
    WriteCategoryNodes(testResult.Test.Categories);
    case testResult.ResultType of
      TTestResultType.MemoryLeak,
        TTestResultType.Failure,
        TTestResultType.Error :
        begin
          Indent;
          WriteXMLLine('<failure>');
          Indent;
          WriteXMLLine('<message>');
          Indent;
          WriteXMLLine(Format('<![CDATA[ %s ]]>', [EscapeForXML(testResult.Message, False, True)]));
          Outdent;
          WriteXMLLine('</message>');
          Outdent;
          Indent;
          WriteXMLLine('<stack-trace>');
          Indent;
          WriteXMLLine(Format('<![CDATA[ %s ]]>', [EscapeForXML(testResult.StackTrace, False, True)]));
          Outdent;
          WriteXMLLine('</stack-trace>');
          Outdent;
          WriteXMLLine('</failure>');
        end;
      TTestResultType.Ignored :
        WriteReason(testResult.Message);
      TTestResultType.Pass :
        begin
          //Its message (Assert.Pass's, or what it logged) as NUnit 2.x writes one for a passed test.
          if testResult.Message <> '' then
            WriteReason(testResult.Message)
          else if testResult.Test.Categories.Count = 0 then
            exit
          else
            Indent;
        end;
    end;
    Outdent;
    WriteXMLLine('</test-case>');

  finally
    Outdent;
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteReason(const AMessage : string);
begin
  Indent;
  WriteXMLLine('<reason>');
  Indent;
  WriteXMLLine('<message>');
  Indent;
  //The logger's own Format, with its invariant format settings.
  WriteXMLLine(Self.Format('<![CDATA[ %s ]]>', [EscapeForXML(AMessage, False, True)]));
  Outdent;
  WriteXMLLine('</message>');
  Outdent;
  WriteXMLLine('</reason>');
end;

procedure TDUnitXXMLNUnitLogger.WriteCategoryNodes(const ACategoryList : TList<string>);
var
  sCategory : string;
begin
  if ACategoryList.Count > 0 then
  begin
    Indent;
    WriteXMLLine('<categories>');
    Indent;
    for sCategory in ACategoryList do
      WriteXMLLine(Format('<category name="%s" />', [EscapeForXML(sCategory)]));
    Outdent;
    WriteXMLLine('</categories>');
    Outdent;
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteXMLLine(const value : string);
var
  bytes : TBytes;
  s : string;
begin
  s := StringOfChar(' ', FIndent) + value + #13#10;
  bytes := TEncoding.UTF8.GetBytes(s);
  FOutputStream.Write(bytes[0], Length(bytes));
end;

{ NUnit 3.x }

function TDUnitXXMLNUnitLogger.NextNUnit3Id : string;
begin
  Result := Self.Format('0-%d', [FNUnit3NextId]);
  Inc(FNUnit3NextId);
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3Results(const RunResults : IRunResults);
var
  fixtureRes : IFixtureResult;
  counts : TNUnit3Counts;
  sExeName : string;
  sCommandLine : string;
  sParam : string;
  sResult : string;
  sSite : string;
  sTimes : string;
  sDuration : string;
  i : integer;
begin
  counts := Default(TNUnit3Counts);
  for fixtureRes in RunResults.FixtureResults do
    CountNUnit3Results(fixtureRes, counts);

  sExeName := ParamStr(0);
  sCommandLine := sExeName;
  for i := 1 to ParamCount do
  begin
    sParam := ParamStr(i);
    if Pos(' ', sParam) > 0 then
      sParam := '"' + sParam + '"';
    sCommandLine := sCommandLine + ' ' + sParam;
  end;

  sResult := NUnit3SuiteResult(counts);
  if (sResult = 'Failed') or (sResult = 'Warning') then
    sSite := 'site="Child" '
  else
    sSite := '';
  sTimes := NUnit3TimeAttributes(RunResults.StartTime, RunResults.FinishTime);
  sDuration := Self.Format('%.6f', [RunResults.Duration.TotalSeconds]);

  FIndent := 0;
  FNUnit3NextId := 1000;

  WriteXMLLine('<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>');
  WriteXMLLine(Self.Format('<test-run id="0" testcasecount="%d" result="%s" %s %sduration="%s">',
    [counts.Total, sResult, NUnit3CountAttributes(counts), sTimes, sDuration]));
  Indent;
  WriteNUnit3CDataElement('command-line', sCommandLine);
  WriteXMLLine(Self.Format('<test-suite type="Assembly" id="%s" name="%s" fullname="%s" runstate="Runnable" testcasecount="%d" result="%s" %s%sduration="%s" %s>',
    [NextNUnit3Id, EscapeForXML(ExtractFileName(sExeName)), EscapeForXML(sExeName), counts.Total, sResult, sSite, sTimes, sDuration,
    NUnit3CountAttributes(counts)]));
  Indent;
  WriteXMLLine('<environment framework-version="DUnitX" culture="en" uiculture="en" />');
  WriteNUnit3SuiteMessage(sResult);
  Outdent;

  for fixtureRes in RunResults.FixtureResults do
    WriteNUnit3FixtureResult(fixtureRes);

  WriteXMLLine('</test-suite>');
  Outdent;
  WriteXMLLine('</test-run>');
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3FixtureResult(const fixtureResult : IFixtureResult);
var
  counts : TNUnit3Counts;
  testResult : ITestResult;
  child : IFixtureResult;
  isFixture : boolean;
  sType : string;
  sFullName : string;
  sClassName : string;
  sResult : string;
  sSite : string;
begin
  counts := Default(TNUnit3Counts);
  CountNUnit3Results(fixtureResult, counts);
  //A fixture or a namespace without any tests is left out, as the NUnit 2.x output leaves it out
  if counts.Total = 0 then
    exit;

  Indent;
  try
    //its a real fixture if the class is not TObject, otherwise it's a namespace.
    isFixture := not fixtureResult.Fixture.TestClass.ClassNameIs('TObject');
    if isFixture then
    begin
      sType := 'TestFixture';
      sFullName := fixtureResult.Fixture.FullName;
      sClassName := Self.Format('classname="%s" ', [EscapeForXML(sFullName)]);
    end
    else
    begin
      sType := 'TestSuite';
      sFullName := JoinedFullName(fixtureResult.Namespace, fixtureResult.Name);
      sClassName := '';
    end;

    sResult := NUnit3SuiteResult(counts);
    if (sResult = 'Failed') or (sResult = 'Warning') then
      sSite := 'site="Child" '
    else
      sSite := '';

    WriteXMLLine(Self.Format('<test-suite type="%s" id="%s" name="%s" fullname="%s" %srunstate="Runnable" testcasecount="%d" result="%s" %s%sduration="%s" %s>',
      [sType, NextNUnit3Id, EscapeForXML(fixtureResult.Name), EscapeForXML(sFullName), sClassName, counts.Total, sResult, sSite,
      NUnit3TimeAttributes(fixtureResult.StartTime, fixtureResult.FinishTime), Self.Format('%.6f', [fixtureResult.Duration.TotalSeconds]),
      NUnit3CountAttributes(counts)]));

    Indent;
    if isFixture then
      WriteNUnit3Properties(fixtureResult.Fixture.Categories, fixtureResult.Fixture.Description);
    WriteNUnit3SuiteMessage(sResult);
    Outdent;

    for testResult in fixtureResult.TestResults do
      WriteNUnit3TestResult(testResult, sFullName);

    for child in fixtureResult.Children do
      WriteNUnit3FixtureResult(child);

    WriteXMLLine('</test-suite>');
  finally
    Outdent;
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3TestResult(const testResult : ITestResult; const AClassName : string);
var
  sRunState : string;
  sResult : string;
  sLabel : string;
  sMessage : string;
  hasContent : boolean;
begin
  Indent;
  try
    sRunState := 'Runnable';
    sLabel := '';
    case testResult.ResultType of
      TTestResultType.Pass :
        sResult := 'Passed';
      TTestResultType.Ignored :
        begin
          sRunState := 'Ignored';
          sResult := 'Skipped';
          sLabel := 'label="Ignored" ';
        end;
      TTestResultType.Warning :
        sResult := 'Warning';
      TTestResultType.Error :
        begin
          sResult := 'Failed';
          sLabel := 'label="Error" ';
        end;
    else
      //Failure, and MemoryLeak which NUnit doesn't know, so it is written as a failure
      sResult := 'Failed';
    end;

    sMessage := testResult.Message;
    hasContent := (testResult.Test.Categories.Count > 0) or (sResult = 'Failed') or (Trim(sMessage) <> '');

    WriteXMLLine(Self.Format('<test-case id="%s" name="%s" fullname="%s" methodname="%s" classname="%s" runstate="%s" result="%s" %s%sduration="%s" asserts="0"%s>',
      [NextNUnit3Id, EscapeForXML(testResult.Test.Name), EscapeForXML(testResult.Test.FullName), EscapeForXML(testResult.Test.MethodName),
      EscapeForXML(AClassName), sRunState, sResult, sLabel, NUnit3TimeAttributes(testResult.StartTime, testResult.FinishTime),
      Self.Format('%.6f', [testResult.Duration.TotalSeconds]), IfThen(hasContent, '', ' /')]));

    if not hasContent then
      exit;

    Indent;
    WriteNUnit3Properties(testResult.Test.Categories);
    if sResult = 'Failed' then
      WriteNUnit3Failure(sMessage, testResult.StackTrace)
    else if Trim(sMessage) <> '' then
      //A skipped test's reason, and the message of a passed test (Assert.Pass's, or what it logged) or a warning
      WriteNUnit3Reason(sMessage);
    Outdent;
    WriteXMLLine('</test-case>');
  finally
    Outdent;
  end;
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3Properties(const ACategoryList : TList<string>; const ADescription : string = '');
var
  sCategory : string;
begin
  if ((ACategoryList = nil) or (ACategoryList.Count = 0)) and (ADescription = '') then
    exit;

  WriteXMLLine('<properties>');
  Indent;
  if ADescription <> '' then
    WriteXMLLine(Self.Format('<property name="Description" value="%s" />', [EscapeForXML(ADescription)]));
  if ACategoryList <> nil then
    for sCategory in ACategoryList do
      WriteXMLLine(Self.Format('<property name="Category" value="%s" />', [EscapeForXML(sCategory)]));
  Outdent;
  WriteXMLLine('</properties>');
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3CDataElement(const AElement : string; const AText : string);
begin
  //The logger's own Format, with its invariant format settings
  WriteXMLLine(Self.Format('<%s><![CDATA[%s]]></%s>', [AElement, EscapeForXML(AText, False, True), AElement]));
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3Reason(const AMessage : string);
begin
  WriteXMLLine('<reason>');
  Indent;
  WriteNUnit3CDataElement('message', AMessage);
  Outdent;
  WriteXMLLine('</reason>');
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3Failure(const AMessage : string; const AStackTrace : string);
begin
  WriteXMLLine('<failure>');
  Indent;
  WriteNUnit3CDataElement('message', AMessage);
  if AStackTrace <> '' then
    WriteNUnit3CDataElement('stack-trace', AStackTrace);
  Outdent;
  WriteXMLLine('</failure>');
end;

procedure TDUnitXXMLNUnitLogger.WriteNUnit3SuiteMessage(const ASuiteResult : string);
begin
  if ASuiteResult = 'Failed' then
  begin
    WriteXMLLine('<failure>');
    Indent;
    WriteNUnit3CDataElement('message', NUNIT3_CHILD_FAILED_MESSAGE);
    Outdent;
    WriteXMLLine('</failure>');
  end
  else if ASuiteResult = 'Warning' then
    WriteNUnit3Reason(NUNIT3_CHILD_WARNING_MESSAGE);
end;

{ TDUnitXXMLNUnitFileLogger }

constructor TDUnitXXMLNUnitFileLogger.Create(const AFilename : string = ''; const ANUnitFormat : TDUnitXNUnitFormat = TDUnitXNUnitFormat.NUnit2);
var
  sXmlFilename : string;
  fileStream : TFileStream;
  lXmlDirectory : string;
const
  DEFAULT_NUNIT_FILE_NAME = 'dunitx-results.xml';
begin
  sXmlFilename := AFilename;

  if sXmlFilename = '' then
    sXmlFilename := ExtractFilePath(ParamStr(0)) + DEFAULT_NUNIT_FILE_NAME;

  lXmlDirectory := ExtractFilePath(sXmlFilename);
  //A bare file name has no folder: ForceDirectories('') raises EInOutError
  //("Unable to create directory") before a single test runs. It means the
  //current folder, which needs no creating.
  if lXmlDirectory <> '' then
    ForceDirectories(lXmlDirectory);

  fileStream := TFileStream.Create(sXmlFilename, fmCreate);

  //base class will destroy the stream;
  inherited Create(fileStream, true, ANUnitFormat);
end;

end.

