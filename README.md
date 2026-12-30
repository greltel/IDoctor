# IDoctor

[![abaplint](https://github.com/greltel/IDoctor/actions/workflows/abaplint.yml/badge.svg)](https://github.com/greltel/IDoctor/actions/workflows/abaplint.yml)
[![unit tests](https://github.com/greltel/IDoctor/actions/workflows/unit.yml/badge.svg)](https://github.com/greltel/IDoctor/actions/workflows/unit.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

IDoctor turns an SAP IDoc into an object tree. You can create an IDoc, load it from the
database, find and change its segments with typed or field-level access, check it against
the syntax of its IDoc type, and save it back.

It was built for two jobs that come up in almost every SAP integration:

- **Changing EDIDD in a user exit or BAdI.** Build the tree from the exit's data records,
  change it, and hand back an EDIDD table with SEGNUM, PSGNUM and HLEVEL renumbered.
- **Fixing IDocs in error status (e.g. 51) in bulk.** Load each IDoc, correct the faulty
  field values, save it, and reprocess it as usual.

```abap
DATA repository TYPE REF TO zif_idoctor_repository.
repository = NEW zcl_idoctor_repository( ).

DATA(idoc) = repository->load( '0000000000471100' ).
LOOP AT idoc->find_all( name  = 'E1EDKA1'
                        field = 'PARVW'
                        value = 'WE' ) INTO DATA(ship_to).
  ship_to->set_value( field = 'PARTN'
                      value = '0000004711' ).
ENDLOOP.
repository->save( idoc ).
COMMIT WORK.
```

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Saving IDocs](#saving-idocs)
- [Security](#security)
- [Architecture](#architecture)
- [Extending IDoctor](#extending-idoctor)
- [Clean core](#clean-core)
- [Tests](#tests)
- [Messages](#messages)
- [Contributing](#contributing)
- [Credits](#credits)
- [License](#license)

## Features

- Create an empty IDoc for any basic type and extension, with a control record of your own,
  or build the tree from EDIDD records. The parent of each segment comes from the IDoc type, so SEGNUM, PSGNUM and HLEVEL
  in the input don't need to be filled.
- Produce EDIDD records again, numbered afresh.
- Write the IDoc as a flat file (`EDI_DC40` / `EDI_DD40` records, as a file port writes
  them) or as IDoc-XML, as one string, e.g. to download it, log it or send it elsewhere.
- Navigate the tree: top-level segments, children, parent, deep search by segment type and
  field value, and every segment in document order.
- Read the status records of an IDoc with their message texts, and go straight to the segment
  an error is about.
- Find a segment by its number and get the number of any segment.
- Read and write segment data field by field (`get_value` / `set_value`) or as a whole
  structure (`get_data` / `set_data` with the DDIC structure of the segment, e.g. `E1EDP01`).
  The setters return the segment, so calls can be chained.
- Add, insert and remove segments. Every structural change is checked against the IDoc
  type: the parent must be right, the order of siblings is kept, and a segment can't occur
  more often than the IDoc type allows.
- List what was changed: every changed field with its old and new value, e.g. for a log or
  for the BAdI `IDOC_DATA_MAPPER`.
- Validate the whole IDoc: the minimum and maximum occurrences of every segment type under
  each parent (mandatory segments included) and the order of siblings.
- Load an IDoc by number and save changed segment contents through SAP's IDoc edit
  interface. The caller keeps the LUW.

## Requirements

- SAP_BASIS 7.50 or higher (ECC on 7.50 or any S/4HANA release). The library code uses
  only constructs available in 7.50.
- **Known limitation:** the unit tests of `ZCL_IDOCTOR_REPOSITORY` use the Function Module
  Test Double Framework (`CL_FUNCTION_TEST_ENVIRONMENT`), which exists from ABAP 7.56. On
  7.50 to 7.55, that class's test include doesn't activate. Until this is resolved, delete
  the local test classes of `ZCL_IDOCTOR_REPOSITORY` on those releases.

## Installation

Install with [abapGit](https://abapgit.org):

1. Create package `Z_IDOCTOR`.
2. Clone this repository into it, online or offline.

The folder `src/demos` becomes subpackage `Z_IDOCTOR_DEMOS` with the demo reports. Delete
that subpackage if you don't want the demos in your system.

| Object | Type | Package | Purpose |
|---|---|---|---|
| `ZCL_IDOCTOR` | Class | `Z_IDOCTOR` | The IDoc: aggregate root, owns every structural rule |
| `ZCL_IDOCTOR_SEGMENT` | Class | `Z_IDOCTOR` | A segment: tree node with typed and field access |
| `ZIF_IDOCTOR_REPOSITORY` | Interface | `Z_IDOCTOR` | Reading IDoc types and IDocs, saving IDocs |
| `ZCL_IDOCTOR_REPOSITORY` | Class | `Z_IDOCTOR` | Implementation through the SAP IDoc interface |
| `ZCX_IDOCTOR_ERROR` | Exception class | `Z_IDOCTOR` | The one exception of IDoctor |
| `ZIDOCTOR` | Message class | `Z_IDOCTOR` | All texts |
| `ZIDOCTOR_DEMO_01` … `_04` | Programs | `Z_IDOCTOR_DEMOS` | Runnable examples |

| Demo | Shows |
|---|---|
| `ZIDOCTOR_DEMO_01` | Build an ORDERS05 IDoc in memory, validate it and list its EDIDD records. Reads and writes no IDoc tables. |
| `ZIDOCTOR_DEMO_02` | Load one IDoc, change a field in the matching segments and save it. Test mode saves nothing. |
| `ZIDOCTOR_DEMO_03` | Fix IDocs in error status in bulk: one LUW per IDoc, authorization check, test mode and a result list with the reason of each error. |
| `ZIDOCTOR_DEMO_04` | The user exit pattern: add a ship-to partner to the EDIDD records of an ORDERS IDoc and show them before and after. Saves nothing. |

## Usage

### Change EDIDD in a user exit or BAdI

Keep the logic in a class of your own and let the exit delegate to it. Typing the EDIDD
parameter generically lets the method accept the exit's table whatever its key. The BAdIs
`IDOC_DATA_MAPPER` and `IDOC_DATA_INSERT` don't take the table back - see the
[next section](#change-or-add-segments-in-idoc_data_mapper-and-idoc_data_insert).

```abap
METHOD add_ship_to.        " IMPORTING control TYPE edidc  CHANGING data TYPE STANDARD TABLE
  DATA(syntax) = repository->read_syntax( idoc_type = control-idoctp
                                          extension = control-cimtyp ).
  DATA(idoc) = zcl_idoctor=>from_edidd( syntax  = syntax
                                        data    = data
                                        control = control ).

  DATA(sold_to) = idoc->find_first( name  = 'E1EDKA1'
                                    field = 'PARVW'
                                    value = 'AG' ).
  DATA(ship_to) = sold_to->insert_after( 'E1EDKA1' ).
  ship_to->set_value( field = 'PARVW'
                      value = 'WE' ).
  ship_to->set_value( field = 'PARTN'
                      value = sold_to->get_value( 'PARTN' ) ).

  data = idoc->to_edidd( ).
ENDMETHOD.
```

Demo `ZIDOCTOR_DEMO_04` shows the complete pattern. What to watch in an exit:

- **Take the exit that sees the whole IDoc.** Some exits run after every single segment, e.g.
  `EXIT_SAPLEINM_002` (purchase order) and `EXIT_SAPLVEDF_002` (invoice). A tree built there
  is built again on every call: an IDoc with 1,000 segments builds 1,000 trees of up to 1,000
  segments. Use the exit that runs once at the end, e.g. `EXIT_SAPLEINM_011` (purchase
  order) or `EXIT_SAPLVEDC_003` (order confirmation). Where there is none, look at the last
  data record first and leave the exit unless it is the segment you are waiting for.
- **Pass the table without its header line.** The tables of an exit have one, so write
  `data = dint_edidd[]`.
- **Catch `ZCX_IDOCTOR_ERROR` in the exit.** SAP's code doesn't expect it, and an exception
  that leaves the exit is a short dump. Decide there what happens to the IDoc: leave the
  records as they are (the method above changes them only when everything went well), or
  raise an exception of the exit, e.g. `DATA_NOT_RELEVANT_FOR_SENDING`.
- **Keep one repository for all calls**, e.g. in a static attribute. `read_syntax( )` reads
  each IDoc type once per repository instance.

### Change or add segments in IDOC_DATA_MAPPER and IDOC_DATA_INSERT

SAP calls these two BAdIs once for every new IDoc, inbound and outbound, right after it has
written the data records. `from_edidd( )` takes their EDID4 table, but they want the changes in
tables of their own.

`IDOC_DATA_MAPPER` changes fields. `changes( )` has what `MAPPING_TAB` needs:

```abap
METHOD if_ex_idoc_data_mapper~process.
  IF control-mestyp <> 'ORDERS'.
    RETURN.
  ENDIF.
  TRY.
      DATA(syntax) = repository->read_syntax( idoc_type = control-idoctp
                                              extension = control-cimtyp ).
      DATA(idoc) = zcl_idoctor=>from_edidd( syntax  = syntax
                                            data    = data
                                            control = control ).
      LOOP AT idoc->find_all( name  = 'E1EDKA1'
                              field = 'PARVW'
                              value = 'WE' ) INTO DATA(ship_to).
        ship_to->set_value( field = 'PARTN'
                            value = '0000004711' ).
      ENDLOOP.

      DATA(changes) = idoc->changes( ).
      IF changes IS INITIAL.
        RETURN.
      ENDIF.
      mapping_tab = VALUE #( FOR change IN changes
                             ( segnum   = change-original_number
                               feldname = change-field_name
                               value    = change-new_value ) ).
      have_to_change  = abap_true.
      protocol-stamid = 'ZMY_MESSAGES'.       " your message for the status record
      protocol-stamno = '001'.
    CATCH zcx_idoctor_error INTO DATA(error).
      have_to_change  = 'E'.                  " SAP logs the message and changes nothing
      protocol-stamid = error->if_t100_message~t100key-msgid.
      protocol-stamno = error->if_t100_message~t100key-msgno.
      protocol-stapa1 = error->if_t100_dyn_msg~msgv1.
      protocol-stapa2 = error->if_t100_dyn_msg~msgv2.
      protocol-stapa3 = error->if_t100_dyn_msg~msgv3.
      protocol-stapa4 = error->if_t100_dyn_msg~msgv4.
  ENDTRY.
ENDMETHOD.
```

- **Fill `PROTOCOL-STAMID` and `PROTOCOL-STAMNO`.** Without them SAP ignores your changes and
  says nothing.
- `MAPPING_TAB-VALUE` has 132 characters: SAP cuts a longer value.
- SAP writes a status record with the old and new value for every changed field.
  `save_type = 'V'` hides the old value there.
- The BAdI changes fields of existing segments only. In `changes( )`, an added segment has
  the number 000000.

`IDOC_DATA_INSERT` adds segments. In `NEW_ENTRIES`, `SEGNUM` is the segment SAP inserts behind,
counted without the new ones, and `COUNTER` orders the new segments. `add( )` finds the place,
`number( )` tells it:

```abap
" idoc: built as above
DATA(text) = idoc->add( 'E1EDKT1' )->set_value( field = 'TDID'
                                                value = 'Z001' ).
DATA(text_line) = text->add( 'E1EDKT2' )->set_value( field = 'TDLINE'
                                                     value = 'Handle with care' ).

DATA(new_segments) = VALUE zcl_idoctor=>ty_segments( ( text ) ( text_line ) ).
LOOP AT new_segments INTO DATA(new_segment).     " in document order
  DATA(count) = sy-tabix.
  DATA(new_entry) = VALUE idoc_insert( segnum  = new_segment->number( ) - count
                                       counter = |{ count WIDTH = 3 ALIGN = RIGHT PAD = '0' }|
                                       segnam  = new_segment->name( ) ).
  new_segment->get_data( IMPORTING data = new_entry-sdata ).
  INSERT new_entry INTO TABLE new_entries.
ENDLOOP.
have_to_change  = abap_true.
protocol-stamid = 'ZMY_MESSAGES'.
protocol-stamno = '002'.
```

`PROTOCOL` is needed here as well. SAP then checks the IDoc against its type and inserts
nothing when it doesn't fit; `idoc->validate( )` tells you why.

### Fix IDocs in error status

```abap
LOOP AT docnums INTO DATA(docnum).
  TRY.
      DATA(idoc) = repository->load( docnum ).
      LOOP AT idoc->find_all( name  = 'E1EDP19'
                              field = 'IDTNR'
                              value = 'OLD-MATERIAL' ) INTO DATA(material).
        material->set_value( field = 'IDTNR'
                             value = 'NEW-MATERIAL' ).
      ENDLOOP.
      repository->save( idoc     = idoc
                        settings = VALUE #( commit = abap_true ) ).
    CATCH zcx_idoctor_error INTO DATA(error).
      ROLLBACK WORK.
      " log error->get_text( ) and continue with the next IDoc
  ENDTRY.
ENDLOOP.
```

`idoc->changes( )` lists the changed fields with old and new value, e.g. to log them or to show
them in a test mode. It compares with the IDoc as it was loaded, also after `save( )`.

One IDoc is one LUW, so a failure never undoes the IDocs before it. Before saving, check that
the user may change the IDoc - see [Security](#security). Demo `ZIDOCTOR_DEMO_03` adds a
selection screen, a test mode, the authorization check and a result list.

### Build an IDoc from scratch

```abap
DATA(idoc) = zcl_idoctor=>create( repository->read_syntax( 'ORDERS05' ) ).

DATA header TYPE e1edk01.
header-curcy = 'EUR'.
idoc->add( 'E1EDK01' )->set_data( header ).

idoc->add( 'E1EDKA1' )->set_value( field = 'PARVW'
                                   value = 'AG'
  )->set_value( field = 'PARTN'
                value = '0000004711' ).

DATA(item) = idoc->add( 'E1EDP01' ).
item->set_value( field = 'MENGE'
                 value = '5' ).
item->add( 'E1EDP19' )->set_value( field = 'IDTNR'
                                   value = 'MAT-4711' ).

DATA(findings) = idoc->validate( ).   " e.g. a mandatory segment that is still missing
DATA(records) = idoc->to_edidd( ).
```

`add( )` puts a segment where the IDoc type puts it, whatever order you add segments in.
`set_value( )` and `set_data( )` return the segment, so several fields can be set in one
chain.

### Send a new IDoc

Give `create( )` a control record with message type and receiver, and hand both parts of the
IDoc to `MASTER_IDOC_DISTRIBUTE`:

```abap
DATA(idoc) = zcl_idoctor=>create( syntax  = repository->read_syntax( 'ORDERS05' )
                                  control = VALUE #( mestyp = 'ORDERS'
                                                     rcvprt = 'LS'
                                                     rcvprn = 'PARTNER01' ) ).
" add and fill the segments as above, then:
DATA(control) = idoc->control( ).
DATA(records) = idoc->to_edidd( ).
DATA created TYPE STANDARD TABLE OF edidc WITH EMPTY KEY.

CALL FUNCTION 'MASTER_IDOC_DISTRIBUTE'
  EXPORTING
    master_idoc_control            = control
  TABLES
    communication_idoc_control     = created
    master_idoc_data               = records
  EXCEPTIONS
    error_in_idoc_control          = 1
    error_writing_idoc_status      = 2
    error_in_idoc_data             = 3
    sending_logical_system_unknown = 4
    OTHERS                         = 5.
IF sy-subrc <> 0.
  ROLLBACK WORK.                       " sy-msgid, sy-msgno and sy-msgv1 to 4 say why
ELSE.
  COMMIT WORK.                         " created: number and status of every IDoc
ENDIF.
```

- **Look at `created`, not only at `sy-subrc`.** SAP also writes an IDoc when something is
  wrong with it, e.g. when it finds no receiver. The call then succeeds, and the status of the
  IDoc says what happened.
- Without `RCVPRT` and `RCVPRN`, SAP creates one IDoc for each receiver the distribution model
  names for the message type. For a logical system (`LS`) that you name yourself, the model must
  allow the message type, otherwise you get `ERROR_IN_IDOC_CONTROL`.
- You need no more of the control record than this. `create( )` fills `IDOCTP` and `CIMTYP` from
  the syntax. SAP makes the IDoc outbound, takes your own logical system as sender when you
  name none, clears `ARCKEY` and gives the IDoc its number.
- An IDoc without segments ends with `ERROR_IN_IDOC_DATA`. SAP works out the hierarchy of the
  segments itself, so their order counts, and `add( )` takes care of that.

### Find out why an IDoc failed, and where

`read_status_records( )` returns the status records of an IDoc with their message texts,
oldest first - so the last one says why the IDoc is in its status. When an application rejects
an inbound IDoc (status 51), it often names the faulty segment as well. SAP numbers the
segments of an IDoc from 000001 in document order, so `find_by_number( )` leads straight to
it:

```abap
DATA(status_records) = repository->read_status_records( docnum ).
DATA(latest) = status_records[ lines( status_records ) ].
" latest-text: the reason, e.g. for a log

IF latest-status = '51' AND latest-segment_number IS NOT INITIAL.
  DATA(idoc) = repository->load( docnum ).
  DATA(faulty) = idoc->find_by_number( latest-segment_number ).
  faulty->set_value( field = 'IDTNR'
                     value = 'NEW-MATERIAL' ).
  repository->save( idoc     = idoc
                    settings = VALUE #( commit = abap_true ) ).
ENDIF.
```

An application may write several records in one run, e.g. one per faulty segment, and the
records of earlier runs stay. `logged_on` and `logged_at` tell the runs apart.

`text` is empty when SAP wrote a status without a message. That is common for a status that
only reports progress, e.g. 01 (IDoc generated) or 50 (IDoc added).

The segment numbers of the status records are those of the IDoc in the database, so look the
segments up before you add or remove any: the number of a segment is the position
`to_edidd( )` gives it now. `segment->number( )` returns it, and it moves when segments are
added or removed in front of the segment. `find_all( )` without a segment type returns every
segment of the IDoc, or of a segment's subtree, in document order.

### Get the IDoc as one string

```abap
DATA(file) = idoc->to_flat_file( ).                            " records separated by LF
DATA(windows_file) = idoc->to_flat_file( cl_abap_char_utilities=>cr_lf ).
DATA(xml) = idoc->to_xml( ).
```

`to_flat_file( )` writes the control record as `EDI_DC40` and one `EDI_DD40` record per
segment, each padded to its full length (524 and 1063 characters). Data records carry the
segment definition (e.g. `E2EDK01005`) where the IDoc type knows it, otherwise the segment
type. Pass an empty string as line break for one continuous block of fixed-length records.

`to_xml( )` writes IDoc-XML: a root element named after the extension (the basic type when
there is none), one `IDOC` element with the control record as `EDI_DC40` and one element
per segment, children nested in their parent. Empty fields are left out, special characters
are escaped, and a namespace slash becomes `_-` (`/ABC/E1HEAD` → `_-ABC_-E1HEAD`).

Both are built in memory from the tree, numbered as `to_edidd( )` numbers them. Neither
writes a file nor sends anything.

### API at a glance

| `ZCL_IDOCTOR` | |
|---|---|
| `create( syntax [control] )` | Empty IDoc |
| `from_edidd( syntax data [control] )` | IDoc from data records |
| `to_edidd( )` | Data records, numbered afresh |
| `to_flat_file( [line_break] )` | Flat file as one string |
| `to_xml( )` | IDoc-XML as one string |
| `control( )` | Control record |
| `segments( [name] )` | Top-level segments |
| `find_first( name [field value] )` / `find_all( [name field value] )` | Deep search; `find_all( )` without type returns every segment |
| `find_by_number( number )` | Segment by its number (SEGNUM) |
| `add( name )` | New top-level segment |
| `changes( )` | Changed fields with old and new value |
| `validate( )` | Findings against the syntax |

| `ZCL_IDOCTOR_SEGMENT` | |
|---|---|
| `name( )`, `parent( )`, `children( [name] )`, `idoc( )` | Navigation |
| `number( )` | Segment number, as `to_edidd( )` gives it now |
| `get_value( field )` / `set_value( field value )` | Field access; `set_value( )` returns the segment |
| `get_data( IMPORTING data )` / `set_data( data )` | Typed access; `set_data( )` returns the segment |
| `find_first( … )` / `find_all( … )` | Search below this segment |
| `add( name )` | New child segment |
| `insert_before( name )` / `insert_after( name )` | New sibling |
| `remove( )` | Removes the segment and everything below it |

| `ZIF_IDOCTOR_REPOSITORY` | |
|---|---|
| `read_syntax( idoc_type [extension] )` | Syntax of an IDoc type |
| `load( docnum )` | IDoc from the database |
| `read_status_records( docnum )` | Status records with message texts, oldest first |
| `save( idoc [settings] )` | Writes changed segment contents |

Every error is a `ZCX_IDOCTOR_ERROR` with its text in message class `ZIDOCTOR`. The T100
key says which error it is.

## Saving IDocs

`save( )` writes through the same IDoc edit interface that transaction WE02 uses
(`EDI_DOCUMENT_OPEN_FOR_EDIT`, `EDI_CHANGE_DATA_SEGMENTS`, `EDI_DOCUMENT_CLOSE_EDIT`):

- **Contents only.** Segment data can be changed. Adding, removing or moving segments of a
  stored IDoc is refused, because SAP's edit interface changes existing data records only.
  See [Extending IDoctor](#extending-idoctor) for the route to structural fixes.
- **Only what changed.** Records whose data is unchanged aren't written. Each stored record
  keeps its own SEGNUM, PSGNUM and HLEVEL.
- **SAP's edit trail.** SAP records the IDoc as edited (status 69 inbound, 32 outbound) and
  keeps the original as a separate IDoc (status 70 / 33). Reprocess edited IDocs as usual:
  with BD87, or with report `RBDAGAIE`, e.g. in a background job.
- **The caller keeps the LUW.** `save( )` doesn't commit unless you ask for it with
  `settings-commit = abap_true`. Otherwise end the LUW with `COMMIT WORK` or
  `ROLLBACK WORK` yourself, right after each `save( )`: SAP releases the lock of the IDoc
  when `save( )` ends, not when you commit.
- **No lost updates.** The IDoc is locked while it is written. If it was changed in the
  database after you loaded it, for example by a user or a reprocessing run, nothing is
  written and you get message `ZIDOCTOR 050`. The check sees committed changes only, so it
  protects you as long as every `save( )` is committed at once. Load the IDoc again after
  each save.

## Security

IDoctor checks no authorizations, and neither do the IDoc edit function modules that
`save( )` calls: whoever can run a program that calls `save( )` can change IDocs through it.
Reading and building IDocs in memory is harmless; saving is not.

A program that saves IDocs therefore checks, before each `save( )`, that the user may change
that IDoc - typically with authorization object `S_IDOCMONI`, which also guards changing
IDocs in WE02:

| Field | Value |
|---|---|
| `ACTVT` | `02` (change) |
| `EDI_DIR` | Direction of the IDoc |
| `EDI_MES` | Message type |
| `EDI_PRN` / `EDI_PRT` | Partner and partner type (the sender of an inbound IDoc, the receiver of an outbound one) |
| `EDI_TCD` | Transaction whose rights apply, e.g. `WE02` |

Verify the fields and values in SU21 for your release. Demo `ZIDOCTOR_DEMO_03` shows the
check (method `check_authority`); a missing authorization ends with message `ZIDOCTOR 064`
for that IDoc and leaves it unchanged.

## Architecture

```mermaid
classDiagram
  direction LR
  class ZCL_IDOCTOR {
    <<aggregate root>>
    +create(syntax, control)$
    +from_edidd(syntax, data, control)$
    +to_edidd()
    +to_flat_file(line_break)
    +to_xml()
    +segments(name)
    +find_first(name, field, value)
    +find_by_number(number)
    +add(name)
    +changes()
    +validate()
  }
  class ZCL_IDOCTOR_SEGMENT {
    <<tree node>>
    +number()
    +get_value(field)
    +set_value(field, value)
    +get_data(data)
    +set_data(data)
    +children(name)
    +add(name)
    +insert_after(name)
    +remove()
  }
  class ZIF_IDOCTOR_REPOSITORY {
    <<interface>>
    +read_syntax(idoc_type, extension)
    +load(docnum)
    +read_status_records(docnum)
    +save(idoc, settings)
  }
  ZCL_IDOCTOR "1" *-- "0..*" ZCL_IDOCTOR_SEGMENT : top-level segments
  ZCL_IDOCTOR_SEGMENT "1" *-- "0..*" ZCL_IDOCTOR_SEGMENT : children
  ZIF_IDOCTOR_REPOSITORY <|.. ZCL_IDOCTOR_REPOSITORY
  ZCL_IDOCTOR_REPOSITORY ..> ZCL_IDOCTOR : builds and saves
```

IDoctor has two layers.

**The model: `ZCL_IDOCTOR` and `ZCL_IDOCTOR_SEGMENT`.** These are pure in-memory objects with
no function module calls and no `SELECT`. Tests and consumers use them directly, so they
have no interfaces of their own.

- `ZCL_IDOCTOR` is the aggregate root. It holds the syntax of the IDoc type, the control
  record and the top-level segments, and it owns every structural rule: the right parent,
  the position among siblings, the maximum number of occurrences, and the mandatory
  segments. It is `CREATE PRIVATE` and offers static creation methods.
- `ZCL_IDOCTOR_SEGMENT` is a node of the tree (composite). It reads and writes its data and
  searches below itself. It hands every structural change to its IDoc, so the root's rules
  can't be bypassed. The two classes are mutual `GLOBAL FRIENDS`, because ABAP has no package
  visibility: only the root can attach or detach nodes. There is no inheritance between them.
- The syntax (`ZCL_IDOCTOR=>TY_SYNTAX`) is plain data. In production it comes from the
  repository. In tests it is built by hand, so the model is tested without any database
  access.

**The boundary: `ZIF_IDOCTOR_REPOSITORY` and `ZCL_IDOCTOR_REPOSITORY`.** This adapter is the
only place that touches anything foreign: IDoc type definitions, IDoc tables and the LUW. It
translates SAP's structures into the model's types and classic exceptions into
`ZCX_IDOCTOR_ERROR`. Consumers depend on the interface, which lets them replace it with a
test double. They create `ZCL_IDOCTOR_REPOSITORY` once, at their entry point (report, exit,
BAdI), and pass it on as a `ZIF_IDOCTOR_REPOSITORY` reference. The class has no aliases, so
a reference typed with the class itself doesn't offer `load( )` and the other methods.

**Field layout.** The segment data (`EDIDD-SDATA`) is the DDIC structure of the segment type
moved into one character field. The repository therefore reads field positions from that
structure, which is the same layout `get_data( )` and `set_data( )` use. Typed access and
field access can never disagree.

## Extending IDoctor

The layers set the rule for every new feature:

| A new feature that… | goes into |
|---|---|
| adds a structural or content rule (e.g. allowed field values) | `ZCL_IDOCTOR`, applied in `validate( )` or in the structural methods |
| adds navigation or convenience on segments | `ZCL_IDOCTOR_SEGMENT`, delegating structural work to the root |
| reads or writes the database, or starts IDoc processing | the boundary: a method of `ZIF_IDOCTOR_REPOSITORY`, or a separate role interface implemented by the adapter once the repository would serve unrelated consumers |

A new method of `ZIF_IDOCTOR_REPOSITORY` is declared with `DEFAULT FAIL`, so that classes that
implement the interface elsewhere stay valid.

**Planned: structural fixes of stored IDocs.** No API changes the structure of a stored
IDoc. The clean route is copy and replace: create a corrected copy
(`EDI_DOCUMENT_OPEN_FOR_CREATE`, `EDI_SEGMENTS_ADD_BLOCK`, `EDI_DOCUMENT_CLOSE_CREATE`, all
classic API) and close the original with a final status.

**Not planned**, because SAP already has it:

| Task | Use |
|---|---|
| Reprocess IDocs | BD87, report `RBDAGAIE` |
| Change the status of an IDoc | Report `RC1_IDOC_SET_STATUS` (ERP and S/4HANA) |
| Send a new outbound IDoc | `MASTER_IDOC_DISTRIBUTE` (classic API) in your program - see [Send a new IDoc](#send-a-new-idoc) |
| Test an inbound IDoc | WE19 |

## Clean core

| Function module | Used by | State in SAP's Cloudification Repository | Clean core level |
|---|---|---|---|
| `IDOCTYPE_READ_COMPLETE` | `read_syntax( )` | classic API | B |
| `IDOC_READ_COMPLETELY` | `load( )`, `read_status_records( )` | classic API | B |
| `EDI_DOCUMENT_OPEN_FOR_EDIT` | `save( )` | classic API | B |
| `EDI_DOCUMENT_CLOSE_EDIT` | `save( )` | classic API | B |
| `EDI_CHANGE_DATA_SEGMENTS` | `save( )` | not classified | C |

`EDI_CHANGE_DATA_SEGMENTS` is the step of SAP's edit interface that hands over changed data
records. It isn't classified, and there is no classic API that changes the data of a stored
IDoc. A level B alternative is copy and replace (see above), which changes the IDoc number.
IDoctor never writes to IDoc tables directly, never modifies SAP objects and uses no object
that SAP marks as noAPI.

All function module calls live in `ZCL_IDOCTOR_REPOSITORY`. Field layouts and type checks
use RTTI (`CL_ABAP_TYPEDESCR`). Demo `ZIDOCTOR_DEMO_03` reads table `EDIDC` to select IDocs,
because no released CDS view exposes IDoc control records.

## Tests

Run the tests in ADT with *Run As → ABAP Unit Test* on package `Z_IDOCTOR`.

- `ZCL_IDOCTOR` and `ZCL_IDOCTOR_SEGMENT` are tested against a small IDoc type that a local
  test helper (`LTH_IDOC`) builds in memory. These tests need no database and no IDoc
  customizing.
- `ZCL_IDOCTOR_REPOSITORY` is tested with doubles of every function module it calls
  (`CL_FUNCTION_TEST_ENVIRONMENT`, ABAP 7.56+). No test reads or writes an IDoc. The tests
  use the standard ORDERS05 segments (`E1EDK01`, `E1EDP01`, `E1EDP19`), whose DDIC structures
  give the field layout.

All test classes are `RISK LEVEL HARMLESS` and `DURATION SHORT`.

### Off-stack

The workflow `unit tests` runs the tests on every push and pull request without an SAP
system: the [abaplint transpiler](https://github.com/abaplint/transpiler) turns the classes
into JavaScript, and [open-abap-core](https://github.com/open-abap/open-abap-core) provides
the SAP standard classes they use. Locally: `npm ci`, then `npm test`.

- `transpiler/ddic/` holds the DDIC types IDoctor uses (`EDIDC`, `EDIDD`, `EDI_IAPI11`, the
  ORDERS05 segments and others), exported from an S/4HANA 2023 system: every field with its
  predefined type, the tables `EDIDC` and `EDIDS` as structures. `EDID4` is written by
  hand and matches S/4HANA 2025. open-abap-core does not contain them. The folder is outside `src/`,
  so abapGit ignores it.
- `transpiler/run_unit_tests.mjs` runs the tests and prints the ABAP message of every
  failure.
- `abap_transpile.json` leaves out the demo reports only. Every unit test runs off-stack.

## Messages

Message class `ZIDOCTOR`:

| Range | Area |
|---|---|
| 001–019 | Building and changing the tree, field and typed access |
| 020–029 | Findings of `validate( )` |
| 030–059 | Repository: reading IDoc types and IDocs, saving |
| 060–069 | Demo reports |

## Contributing

Issues and pull requests are welcome.

- Every change keeps the layers: no function module calls, `SELECT` statements or
  `COMMIT WORK` in the model.
- New code follows [Clean ABAP](https://github.com/SAP/styleguides/blob/main/clean-abap/CleanABAP.md),
  documents every public declaration with ABAP Doc, and comes with ABAP Unit tests.
- The code must activate on ABAP 7.50. [abaplint](https://abaplint.org) checks this on every
  push and pull request (`abaplint.json`, syntax version `v750`). To run it locally with the
  same version as the pipeline: `npm run lint`.
- The unit tests also run off-stack (see [Tests](#tests)). A DDIC type the code starts to use
  needs a stand-in in `transpiler/ddic/`.

## Credits

The idea of treating an IDoc as an object tree comes from Mateusz Adamus's
[IDoc-with-ABAP-OOP](https://github.com/peyn/IDoc-with-ABAP-OOP) (MIT, 2020) and his blog
post [IDoc modification made easy with ABAP Object Oriented Programming](https://community.sap.com/t5/application-development-blog-posts/idoc-modification-made-easy-with-abap-object-oriented-programming/ba-p/13477767).
IDoctor is an independent implementation and contains no code from that project.

## License

[MIT](LICENSE)
