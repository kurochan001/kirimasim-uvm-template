# Guide to building an environment

[日本語](building.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.0, UVM 2020.3.2.

How this verification environment is built, step by step, in the order in which you would build one for your own design. Each step says what to do, what was decided here and why, and how it was checked. Each milestone of the [plan](../PLAN.md#15-milestones) adds its steps. The parts written so far, from M1a and M1b, go from the specification to the verification items.

## Step 1: the specification

Everything that follows is checked against the specification. A gap found here costs a question. Found later, it costs a wrong test.

### What to do

1. If your design has a specification in Word, use it. If it has none, start from the [template](../templates/spec_template.docx). Its green paragraphs tell what each chapter needs.
2. Read it with these questions, and settle each answer with its authors:
   - What happens on each error: what stops, what is reported, and how does software go on?
   - What happens when two things come in the same cycle?
   - What are the first and the last legal values, and what happens just outside them?
   - What may the environment do, and what must it never do?
   - From which event to which event is each time measured?
3. Write down what is deliberately not specified. A test must not check it.

### What was decided here

The [specification of cmd_dma](../dut/cmd_dma_spec.docx) is written from the template. These decisions shape the environment:

| Question | Decision | Why |
| --- | --- | --- |
| How many commands run at once? | One executes, and one more may be fetched ahead | The order of memory accesses is defined, so the [scoreboard](../GLOSSARY.md#scoreboard) can predict the memory. The fetch ahead still makes reads of two IDs overlap |
| May the read data of the two IDs be interleaved? | Yes, beat by beat | It is legal in AXI4, and routing by RID costs little. The memory agent can then exercise it |
| What does a failed fetch do? | It stops its queue. The same entry is fetched again after software enables the queue | The command ID is not known, so no completion can report it |
| What does a failed completion write do? | It halts the engine until software enables it again | The completion queue cannot report its own failure |
| What does the destination hold after an error, or when source and destination overlap? | Not specified inside the range. Nothing changes outside it | The check that matters is the one outside the range |
| How exact are the times? | Exact for the registers, a range of cycles for the interrupt, a limit for the performance | An exact cycle number would turn each change of the pipeline into a false failure |

One gap was found while the registers were written. The doorbell of the completion queue was first accepted only while the engine was enabled. Software that disabled the engine with a full completion queue could then never make room, and the engine would stay busy for ever. It is now accepted also while the engine is busy. A question such as "what if it is disabled while it waits?" finds gaps of this kind in any specification.

### How it was checked

`dv.py vplan extract` reads the Word file and writes its text to [vplan/spec.txt](../../vplan/spec.txt) and `vplan/spec.json`, with a number for each paragraph and each table row:

<!-- run -->
```sh
python3 scripts/dv.py vplan extract docs/dut/cmd_dma_spec.docx --check
```

With `--check` it compares the files and writes nothing. CI runs it, so the text in the repository is always that of the Word file, and git shows what a new version of the specification changes. A file with tracked changes is refused, because a script cannot know which version of the text holds. Figures are counted and not read, so a behaviour must not stand in a figure alone.

## Step 2: the register description

The same registers appear in the RTL, in the [register model](../GLOSSARY.md#register-model) of UVM, in the C code and in the documents. Written by hand, the copies drift apart.

### What to do

1. Write the registers once, in a TOML file. The head of [cmd_dma_regs.toml](../../rtl/regs/cmd_dma_regs.toml) explains the keys. An AI assistant can draft it from the register table of the specification.
2. Generate the rest:

   ```sh
   python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml
   ```

3. Commit the generated files, and never edit them.

### What was decided here

- The access types are RW, RO, W1C and WO. If your registers need another type, add it to the generator with its tests.
- The limits on writes are in the description: ranges of values, and the conditions under which a write is accepted. The RTL refuses other writes with [PSLVERR](../GLOSSARY.md#pslverr), the register model draws its random values within the ranges, and the documents show them.
- Registers with such limits stay out of UVM's bit-bash sequence, which writes any value. The model has a function for this, `exclude_from_bit_bash()`. These registers need tests of their own.
- SystemRDL and IP-XACT are not used, so that no dependency is added.

### How it was checked

<!-- run -->
```sh
python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml --check
```

- The unit tests compare the register table and the limits of both Word files with the description, cell by cell.
- `tests/sims/run.py` simulates the generated RTL by itself, and then with the generated model and UVM's reset and bit-bash sequences.
- Eleven faults were planted in the generated RTL, one at a time, such as a clear that wins over a set and a limit that is wrong by one. The simulation without UVM found each of them. This was done once, by hand. The [mutants](../GLOSSARY.md#mutant) of M2 will make such checks part of the regression.

## Step 3: the blocks

### What to do

1. List the blocks of the design, with the sources, the clock and the reset of each, as in [blocks.toml](../strategy/blocks.toml).
2. Look for small blocks with control logic, such as an arbiter or a pointer with a full flag. Keep each in a file of its own without packages, so that the formal tools can take it.
3. Leave the choice of methods open until the facts are there. The [rules of the assessment](../strategy/assessment-rules.md) show which facts count and why.

### What was decided here

The blocks come from section 4.4 of the [plan](../PLAN.md#44-blocks-and-size). The assessment drafts candidates and never decides. A tool that refused a block or ran out of time is recorded as that, not as "unsuitable".

### How it was checked

The list is checked by a unit test. The rules are a design only: the script that applies them comes in M2.

## Step 4: the verification item table

Before a test is written, the table says what has to be verified, and from which words of the specification that follows. The [guide to the table](vplan.md) explains the work in full. This step says what was done for the example.

### What to do

1. Write an empty workbook, and the register rows from the register description:

   ```sh
   python3 scripts/dv.py vplan template --kind items --name my_block --out vplan/my_block_items.xlsx
   python3 scripts/dv.py vplan registers --registers rtl/regs/my_block_regs.toml
   ```

2. Draft the other rows, by hand or with an AI assistant and the [prompt](../ai/PROMPT_ITEMS.md).
3. Run `dv.py vplan check` and correct the rows until no error is left.
4. Review each row with the [checklist](../ai/REVIEW.md), and answer the questions with the authors of the specification.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where do the requirements live? | In the same workbook as the items and the tests | One file to review, and references that a script can follow |
| How is a requirement tied to the specification? | By an exact quote and its section, not by the number of a paragraph | The number changes when a text is added. The words do not |
| What happens to text that states no requirement? | A note says why | Otherwise a forgotten paragraph looks the same as an unimportant one |
| How many methods has an item? | One | Each result, and the limits of each method, stay visible |

### How it was checked

- The unit tests give the checks a small table without an error, and then one fault at a time. Sixteen faults were planted in the scripts themselves, once, by hand. The unit tests found fourteen. Tests for the other two were added.
- The committed templates are compared with the command that writes them, and kirimasim-regress reads both:

<!-- run: openpyxl kirimasim-regress -->
```sh
python3 scripts/dv.py vplan template --kind items --out docs/templates/items_template.xlsx --check
python3 scripts/dv.py vplan template --kind items --out docs/templates/items_template.ja.xlsx --headings ja --check
```

## Next

Step 5, the verification plan with the strategy and the schedule, comes with M1c.
