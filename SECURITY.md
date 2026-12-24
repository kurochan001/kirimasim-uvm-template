# Security policy

[日本語](SECURITY.ja.md) · This English text is the main version; where the two differ, this text holds.

## Reporting a vulnerability

Please report security vulnerabilities privately through GitHub's private vulnerability reporting: open the Security tab of [this repository](https://github.com/kurochan001/kirimasim-uvm-template) and choose "Report a vulnerability". Do not open a public issue for a security problem.

We will acknowledge the report, investigate, and coordinate a fix and disclosure with you.

## Scope

This policy covers the files of this repository, including the scripts, the workflows and the parts that a project made from the template keeps. Report a vulnerability in the simulator under the [security policy of kirimasim](https://github.com/kurochan001/kirimasim/blob/main/SECURITY.md). If you are not sure where a problem belongs, report it here.

## Supported versions

Fixes go to the `main` branch. A maintenance window for tagged [releases](https://github.com/kurochan001/kirimasim-uvm-template/releases) has not been published. A project keeps the scripts that it was made with, so a fix does not reach it by itself ([how to take in a later version](docs/ADAPTING.md#take-in-a-later-version-of-the-template)).

When reporting a vulnerability, include the release tag or the commit from `git rev-parse HEAD`. If you found it in a project made from the template, say so, and give the commit of the template if you know it. Remove personal data and paths of your machine from logs, and do not attach files of a real project.
