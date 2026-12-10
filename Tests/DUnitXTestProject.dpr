{***************************************************************************}
{                                                                           }
{           DUnitX                                                          }
{                                                                           }
{           Originally part of DUnitX, by Vincent Parrett & Contributors    }
{           Modified (C) 2026 Ian Branch (GITLAK Software) - gllDUnitX fork }
{                                                                           }
{           Licensed under the Apache License, Version 2.0                  }
{           http://www.apache.org/licenses/LICENSE-2.0                      }
{                                                                           }
{***************************************************************************}

program DUnitXTest_D13;

{$APPTYPE CONSOLE}

// GITLAK ( 2026-11-19 ): deliberately NOT run through GllDUnitX.SuiteRunner, unlike the estate's other suites.  This
// is the framework's own suite: DUnitX.Tests.MemoryLeaks leaks memory on purpose to test leak reporting, which the
// per-test FastMM5 leak monitor would flag as failures, and the suite tests the runner machinery SuiteRunner is built on.
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  DunitX.Init,
  DUnitX.Tests.Assert in 'DUnitX.Tests.Assert.pas',
  DUnitX.Tests.DUnitCompatibility in 'DUnitX.Tests.DUnitCompatibility.pas',
  DUnitX.Tests.Example in 'DUnitX.Tests.Example.pas',
  DUnitX.Tests.Framework in 'DUnitX.Tests.Framework.pas',
  DUnitX.Tests.IoC in 'DUnitX.Tests.IoC.pas',
  DUnitX.Tests.TestFixture in 'DUnitX.Tests.TestFixture.pas',
  DUnitX.Tests.Utils.XML in 'DUnitX.Tests.Utils.XML.pas',
  DUnitX.Tests.WeakReference in 'DUnitX.Tests.WeakReference.pas',
  DUnitX.Tests.Loggers.XML.NUnit in 'DUnitX.Tests.Loggers.XML.NUnit.pas',
  DUnitX.SingleNameSpace in 'DUnitX.SingleNameSpace.pas',
  DUnitX.Tests.MemoryLeaks in 'DUnitX.Tests.MemoryLeaks.pas',
  DUnitX.Tests.CommandLineParser in 'DUnitX.Tests.CommandLineParser.pas',
  DUnitX.Tests.CategoryParser in 'DUnitX.Tests.CategoryParser.pas',
  DUnitX.Tests.TestNameParser in 'DUnitX.Tests.TestNameParser.pas',
  DUnitX.Tests.Inheritance in 'DUnitX.Tests.Inheritance.pas',
  DUnitX.Tests.ConsoleWriter.Base in 'DUnitX.Tests.ConsoleWriter.Base.pas',
  DUnitX.Tests.TestDataProvider in 'DUnitX.Tests.TestDataProvider.pas',
  DUnitX.Tests.IgnoreFixture in 'DUnitX.Tests.IgnoreFixture.pas',
  DUnitX.Tests.Utils in 'DUnitX.Tests.Utils.pas',
  DUnitX.Tests.UtilsHelpers in 'DUnitX.Tests.UtilsHelpers.pas',
  DUnitX.Tests.Loggers.XML.JUnit in 'DUnitX.Tests.Loggers.XML.JUnit.pas',
  DUnitX.Tests.Loggers.Console in 'DUnitX.Tests.Loggers.Console.pas',
  DUnitX.Tests.Loggers.GUI.VCL in 'DUnitX.Tests.Loggers.GUI.VCL.pas',
  GllDUnitX.RtlTaskCaches in '..\Source\Gll\GllDUnitX.RtlTaskCaches.pas',
  GllDUnitX.Tests.RtlTaskCaches in 'GllDUnitX.Tests.RtlTaskCaches.pas',
  GllDUnitX.HeapReading in '..\Source\Gll\GllDUnitX.HeapReading.pas',
  GllDUnitX.Tests.HeapReading in 'GllDUnitX.Tests.HeapReading.pas',
  GllDUnitX.LeakTrace in '..\Source\Gll\GllDUnitX.LeakTrace.pas',
  GllDUnitX.Tests.LeakTrace in 'GllDUnitX.Tests.LeakTrace.pas',
  GllDUnitX.LeakMonitor in '..\Source\Gll\GllDUnitX.LeakMonitor.pas',
  GllDUnitX.LeakConfirm in '..\Source\Gll\GllDUnitX.LeakConfirm.pas',
  GllDUnitX.SuiteRunner in '..\Source\Gll\GllDUnitX.SuiteRunner.pas',
  GllDUnitX.Tests.LiveDisplay in 'GllDUnitX.Tests.LiveDisplay.pas',
  GllDUnitX.Concurrent in '..\Source\Gll\GllDUnitX.Concurrent.pas',
  GllDUnitX.Tests.Concurrent in 'GllDUnitX.Tests.Concurrent.pas';

// Named explicitly: this file is DUnitXTestProject.dpr, but the version resource is generated beside the .dproj as
// DUnitXTest_D13.res, so {$R *.res} would look for a DUnitXTestProject.res that does not exist.
{$R DUnitXTest_D13.res}

var
  runner: ITestRunner;
  results: IRunResults;
  logger: ITestLogger;
  nunitLogger : ITestLogger;
begin
  try
    //Check command line options, will exit if invalid
    TDUnitX.CheckCommandLine;
    //Create the test runner
    runner := TDUnitX.CreateRunner;
    //Tell the runner to use RTTI to find Fixtures
    runner.UseRTTI := True;
    //When true, Assertions must be made during tests;
    runner.FailsOnNoAsserts := False;

    //tell the runner how we will log things
    //Log to the console window if desired
    if TDUnitX.Options.ConsoleMode <> TDunitXConsoleMode.Off then
    begin
      logger := TDUnitXConsoleLogger.Create(TDUnitX.Options.ConsoleMode = TDunitXConsoleMode.Quiet);
      runner.AddLogger(logger);
    end;
    //Generate an NUnit compatible XML File
    nunitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
    runner.AddLogger(nunitLogger);

    //Run tests
    results := runner.Execute;
    if not results.AllPassed then
      System.ExitCode := EXIT_ERRORS;

    //Pause only when asked to (--exit:Pause); the default, Continue, lets unattended runs finish.
    if TDUnitX.Options.ExitBehavior = TDUnitXExitBehavior.Pause then
    begin
      System.Write('Done.. press <Enter> key to quit.');
      System.Readln;
    end;
  except
    on E: Exception do
    begin
      //A run that dies before or during Execute must not report success.
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
end.
