# Approved open-source tools and uses for kirimasim-uvm-template

[日本語](OPEN_SOURCE_TOOLS.ja.md) · [README](../README.md) · [AI policy](../AI_POLICY.md)

Validate the supplied example against its specification and independent checks. Recheck the requirements for a generated project. Keep private mutations and answers out of evaluation sessions.

The table distinguishes minimum requirements (≥), pinned versions and examples of tested configurations. Use each tool only for the purpose shown.

| Tool | Approved use | Conditions and limits | Evidence |
| --- | --- | --- | --- |
| kirimasim, Accellera UVM, Kirima UVM | Run UVM tests and examine waveforms. | Record simulator revision, library, mode and seed. Check the scoreboard independently of the RTL. | [User manual](manual/USER_MANUAL.md) · [local_ci.py](../tools/local_ci.py) |
| kirimasim-regress, openpyxl | Check plans and run regressions from the workbooks. | Keep the original attempts. The smoke test can run without the spreadsheet packages. | [README](../README.md) · [User manual](manual/USER_MANUAL.md) |
| kirimasim-formal, kirimasim-formal-native, kirimasim-unr | Check properties, replay counterexamples and investigate coverage gaps. | State block, bound and assumptions. Validate witnesses on the design before adding a test. | [formal.yml](../.github/workflows/formal.yml) · [README](../README.md) |
| Python ≥ 3.12, unittest, Surfer | Run local checks and view waveforms. | Report the checks actually run. Waveform display helps diagnose a failure without changing the expected value. | [local_ci.py](../tools/local_ci.py) · [README](../README.md) |

## Other uses and source access

For an unlisted tool or a different use, [ask the maintainers](https://github.com/kurochan001/kirimasim-uvm-template/issues/new/choose) first. Include the name, version, purpose and proposed evidence. Prior use in CI does not qualify a result as an expected value.

Running a tool grants no permission to inspect or port its source. Keep GPL or LGPL source out of implementation sessions. Follow the [commercial EDA restrictions and approval process](../AI_POLICY.md).
