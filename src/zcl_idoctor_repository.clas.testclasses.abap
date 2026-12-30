"! The repository against doubles of every function module it calls (Function Module Test
"! Double Framework, ABAP 7.56 and later) - no test reads or writes an IDoc. The segment types
"! are the standard ORDERS05 segments, so that their DDIC structures give the field layout.
CLASS ltc_repository DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    TYPES ty_segment_rows TYPE STANDARD TABLE OF edi_iapi11 WITH EMPTY KEY.
    TYPES ty_stored_statuses TYPE STANDARD TABLE OF edids WITH EMPTY KEY.

    CONSTANTS docnum TYPE edidc-docnum VALUE '0000000000004711'.
    CONSTANTS idoc_type TYPE edidc-idoctp VALUE 'ORDERS05'.
    " any message that exists wherever the tests run: IDoc &1 does not exist
    CONSTANTS:
      BEGIN OF known_message,
        id     TYPE edids-stamid VALUE 'ZIDOCTOR',
        number TYPE edids-stamno VALUE '030',
      END OF known_message.

    CLASS-DATA function_modules TYPE REF TO if_function_test_environment.
    DATA cut TYPE REF TO zif_idoctor_repository.

    CLASS-METHODS class_setup.
    METHODS setup.

    METHODS when_loaded_then_tree FOR TESTING RAISING cx_static_check.
    METHODS when_field_read_then_ddic_pos FOR TESTING RAISING cx_static_check.
    METHODS given_no_idoc_load_raises FOR TESTING RAISING cx_static_check.
    METHODS when_read_then_group_counts FOR TESTING RAISING cx_static_check.
    METHODS when_read_then_optional_min_0 FOR TESTING RAISING cx_static_check.
    METHODS when_read_twice_then_one_call FOR TESTING RAISING cx_static_check.
    METHODS given_unknown_type_raises FOR TESTING RAISING cx_static_check.
    METHODS when_saved_then_change_written FOR TESTING RAISING cx_static_check.
    METHODS when_saved_then_no_commit FOR TESTING RAISING cx_static_check.
    METHODS given_commit_then_committed FOR TESTING RAISING cx_static_check.
    METHODS given_no_change_no_write FOR TESTING RAISING cx_static_check.
    METHODS given_new_segment_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_db_change_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_locked_idoc_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_no_number_save_raises FOR TESTING RAISING cx_static_check.
    METHODS when_read_twice_then_same FOR TESTING RAISING cx_static_check.
    METHODS when_read_then_cardinalities FOR TESTING RAISING cx_static_check.
    METHODS given_no_structure_no_fields FOR TESTING RAISING cx_static_check.
    METHODS given_new_last_segment_raises FOR TESTING RAISING cx_static_check.
    METHODS given_other_segments_raises FOR TESTING RAISING cx_static_check.
    METHODS given_segment_unknown_raises FOR TESTING RAISING cx_static_check.
    METHODS given_no_relation_raises FOR TESTING RAISING cx_static_check.
    METHODS given_invalid_number_raises FOR TESTING RAISING cx_static_check.
    METHODS given_idoc_gone_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_status_fixed_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_not_open_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_change_refused_raises FOR TESTING RAISING cx_static_check.
    METHODS given_change_not_open_raises FOR TESTING RAISING cx_static_check.
    METHODS given_db_error_save_raises FOR TESTING RAISING cx_static_check.
    METHODS given_close_not_open_raises FOR TESTING RAISING cx_static_check.
    METHODS when_status_read_then_fields FOR TESTING RAISING cx_static_check.
    METHODS given_two_statuses_then_order FOR TESTING RAISING cx_static_check.
    METHODS given_no_status_then_empty FOR TESTING RAISING cx_static_check.
    METHODS given_no_idoc_status_raises FOR TESTING RAISING cx_static_check.
    METHODS given_sap_message_then_t100 FOR TESTING RAISING cx_static_check.
    METHODS given_text_only_then_filled FOR TESTING RAISING cx_static_check.
    METHODS given_foreign_id_then_own_text FOR TESTING RAISING cx_static_check.
    METHODS given_no_qualifier_then_t100 FOR TESTING RAISING cx_static_check.
    METHODS given_numbers_in_text_filled FOR TESTING RAISING cx_static_check.
    METHODS given_ampersand_in_value_kept FOR TESTING RAISING cx_static_check.
    METHODS given_no_extension_no_brackets FOR TESTING RAISING cx_static_check.
    METHODS given_unknown_ext_then_named FOR TESTING RAISING cx_static_check.

    METHODS loaded_idoc
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor
      RAISING   zcx_idoctor_error.

    METHODS second_item
      IMPORTING idoc          TYPE REF TO zcl_idoctor
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    METHODS configure_idoc.

    METHODS configure_status
      IMPORTING status_records TYPE ty_stored_statuses.

    "! Text that read_status_records( ) makes of a single record
    METHODS text_of
      IMPORTING status_record TYPE edids
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_idoctor_error.

    "! Text of known_message in the logon language
    METHODS message_text
      IMPORTING parameter     TYPE csequence
      RETURNING VALUE(result) TYPE string.

    METHODS configure_syntax.

    METHODS configure_edit
      IMPORTING control TYPE edidc.

    METHODS verify_close
      IMPORTING update TYPE abap_bool
                commit TYPE abap_bool.

    METHODS stored_control
      RETURNING VALUE(result) TYPE edidc.

    METHODS stored_records
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_data_records.

    METHODS segment_rows
      RETURNING VALUE(result) TYPE ty_segment_rows.
ENDCLASS.


CLASS ltc_repository IMPLEMENTATION.

  METHOD class_setup.
    " every function module the repository calls is doubled - that is what keeps the tests HARMLESS
    function_modules = cl_function_test_environment=>create( VALUE #( ( 'IDOC_READ_COMPLETELY' )
                                                                      ( 'IDOCTYPE_READ_COMPLETE' )
                                                                      ( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )
                                                                      ( 'EDI_CHANGE_DATA_SEGMENTS' )
                                                                      ( 'EDI_DOCUMENT_CLOSE_EDIT' ) ) ).
  ENDMETHOD.


  METHOD setup.
    function_modules->clear_doubles( ).
    cut = NEW zcl_idoctor_repository( ).
  ENDMETHOD.


  METHOD when_loaded_then_tree.
    DATA(idoc) = loaded_idoc( ).

    DATA(material) = idoc->find_first( 'E1EDP19' ).

    cl_abap_unit_assert=>assert_equals( act = material->parent( )->get_value( 'POSEX' )
                                        exp = `000010`
                                        msg = `The material must hang under the item stored before it` ).
  ENDMETHOD.


  METHOD when_field_read_then_ddic_pos.
    DATA(idoc) = loaded_idoc( ).

    DATA(header) = idoc->find_first( 'E1EDK01' ).

    cl_abap_unit_assert=>assert_equals( act = header->get_value( 'CURCY' )
                                        exp = `EUR`
                                        msg = `Fields must sit where the DDIC structure of the segment puts them` ).
  ENDMETHOD.


  METHOD given_no_idoc_load_raises.
    function_modules->get_double( 'IDOC_READ_COMPLETELY' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_NOT_EXIST' ).

    TRY.
        cut->load( docnum ).
        cl_abap_unit_assert=>fail( msg = `A missing IDoc must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '030'
                                            msg = `Wrong error - expected: IDoc does not exist` ).
    ENDTRY.
  ENDMETHOD.


  METHOD when_read_then_group_counts.
    configure_syntax( ).

    DATA(syntax) = cut->read_syntax( idoc_type ).

    DATA(item) = syntax-segments[ segment_type = 'E1EDP01' ].
    cl_abap_unit_assert=>assert_equals( act = item-max_occurrence
                                        exp = 999999
                                        msg = `The first segment of a group must take the group's maximum` ).
    cl_abap_unit_assert=>assert_equals( act = item-min_occurrence
                                        exp = 1
                                        msg = `A mandatory group must occur at least once` ).
  ENDMETHOD.


  METHOD when_read_then_optional_min_0.
    configure_syntax( ).

    DATA(syntax) = cut->read_syntax( idoc_type ).

    DATA(material) = syntax-segments[ segment_type = 'E1EDP19' ].
    cl_abap_unit_assert=>assert_equals( act = material-min_occurrence
                                        exp = 0
                                        msg = `An optional segment must have no lower bound, whatever OCCMIN says` ).
  ENDMETHOD.


  METHOD when_read_twice_then_one_call.
    configure_syntax( ).

    cut->read_syntax( idoc_type ).
    cut->read_syntax( idoc_type ).

    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->verify( )->is_called_once( ).
  ENDMETHOD.


  METHOD given_unknown_type_raises.
    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'OBJECT_UNKNOWN' ).

    TRY.
        cut->read_syntax( idoc_type ).
        cl_abap_unit_assert=>fail( msg = `An unknown IDoc type must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '032'
                                            msg = `Wrong error - expected: IDoc type does not exist` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_no_extension_no_brackets.
    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'OBJECT_UNKNOWN' ).

    TRY.
        cut->read_syntax( idoc_type ).
        cl_abap_unit_assert=>fail( msg = `An unknown IDoc type must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_true( act = xsdbool( error->get_text( ) NS '(' )
                                          msg = `Without an extension the message must not show empty brackets` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_unknown_ext_then_named.
    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'OBJECT_UNKNOWN' ).

    TRY.
        cut->read_syntax( idoc_type = idoc_type
                          extension = 'ZEXTENSION' ).
        cl_abap_unit_assert=>fail( msg = `An unknown extension must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_true( act = xsdbool( error->get_text( ) CS 'ZEXTENSION' )
                                          msg = `The message must name the extension: it may be the unknown one` ).
    ENDTRY.
  ENDMETHOD.


  METHOD when_saved_then_change_written.
    DATA item TYPE e1edp01.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).

    cut->save( idoc ).

    " only the changed record is handed over, with the numbers it has in the database
    DATA(records) = stored_records( ).
    DATA(expected_record) = records[ 4 ].
    item = expected_record-sdata.
    item-menee = 'KGM'.
    expected_record-sdata = item.
    DATA(change) = function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' ).
    DATA(expected_change) = change->create_input_configuration(
      )->set_table_parameter( name  = 'IDOC_CHANGED_DATA_RANGE'
                              value = VALUE zcl_idoctor=>ty_data_records( ( expected_record ) ) ).
    change->verify( expected_change )->is_called_once( ).
  ENDMETHOD.


  METHOD when_saved_then_no_commit.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).

    cut->save( idoc ).

    verify_close( update = abap_true
                  commit = abap_false ).
  ENDMETHOD.


  METHOD given_commit_then_committed.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).

    cut->save( idoc     = idoc
               settings = VALUE #( commit = abap_true ) ).

    verify_close( update = abap_true
                  commit = abap_true ).
  ENDMETHOD.


  METHOD given_no_change_no_write.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).

    cut->save( idoc ).

    function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' )->verify( )->is_never_called( ).
    verify_close( update = abap_false
                  commit = abap_false ).
  ENDMETHOD.


  METHOD given_new_segment_save_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->add( 'E1EDP19' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A segment that is not in the database must not be saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '038'
                                            msg = `Wrong error - expected: only contents can be saved` ).
    ENDTRY.

    function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' )->verify( )->is_never_called( ).
    " the IDoc opened for the save is closed again without update
    verify_close( update = abap_false
                  commit = abap_false ).
  ENDMETHOD.


  METHOD given_db_change_save_raises.
    DATA(idoc) = loaded_idoc( ).
    DATA(changed_control) = stored_control( ).
    changed_control-updtim = '120501'.
    configure_edit( changed_control ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `An IDoc changed in the database since loading must not be saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '050'
                                            msg = `Wrong error - expected: changed after it was loaded` ).
    ENDTRY.

    function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' )->verify( )->is_never_called( ).
    verify_close( update = abap_false
                  commit = abap_false ).
  ENDMETHOD.


  METHOD given_locked_idoc_save_raises.
    DATA(idoc) = loaded_idoc( ).
    function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_FOREIGN_LOCK' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A locked IDoc must not be saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '035'
                                            msg = `Wrong error - expected: locked by another user` ).
    ENDTRY.

    function_modules->get_double( 'EDI_DOCUMENT_CLOSE_EDIT' )->verify( )->is_never_called( ).
  ENDMETHOD.


  METHOD given_no_number_save_raises.
    configure_syntax( ).
    DATA(idoc) = zcl_idoctor=>create( cut->read_syntax( idoc_type ) ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `An IDoc that was never stored must not be saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '039'
                                            msg = `Wrong error - expected: the IDoc has no number` ).
    ENDTRY.

    function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )->verify( )->is_never_called( ).
  ENDMETHOD.


  METHOD when_read_twice_then_same.
    configure_syntax( ).
    DATA(first_read) = cut->read_syntax( idoc_type ).

    DATA(second_read) = cut->read_syntax( idoc_type ).

    cl_abap_unit_assert=>assert_equals( act = second_read
                                        exp = first_read
                                        msg = `The syntax kept from the first read must be complete` ).
  ENDMETHOD.


  METHOD when_read_then_cardinalities.
    DATA(rows) = VALUE ty_segment_rows(
      ( nr = '0001' segmenttyp = 'E1EDK01' hlevel = '02' mustfl = abap_true occmin = '0' occmax = '1' )
      ( nr = '0002' segmenttyp = 'E1EDP01' hlevel = '02' parflg = abap_true mustfl = abap_true
        occmin = '3' occmax = '7' )
      ( nr = '0003' segmenttyp = 'E1EDP19' hlevel = '02' parflg = abap_true mustfl = abap_true
        occmin = '1' occmax = '1' grp_occmin = '5' grp_occmax = '9' )
      ( nr = '0004' segmenttyp = 'E1EDKA1' hlevel = '02' parflg = abap_true
        occmin = '1' occmax = '1' grp_mustfl = abap_true grp_occmin = '2' grp_occmax = '4' ) ).
    DATA(double) = function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' ).
    DATA(output) = double->create_output_configuration( )->set_table_parameter( name  = 'PT_SEGMENTS'
                                                                                value = rows ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).

    DATA(syntax) = cut->read_syntax( idoc_type ).

    cl_abap_unit_assert=>assert_equals(
      act = VALUE string_table( FOR segment IN syntax-segments
                                ( |{ segment-segment_type } { segment-min_occurrence } { segment-max_occurrence }| ) )
      exp = VALUE string_table( ( `E1EDK01 1 1` ) ( `E1EDKA1 2 4` ) ( `E1EDP01 3 7` ) ( `E1EDP19 0 9` ) )
      msg = `A group takes its own flag and counts, any other segment those of its row` ).
  ENDMETHOD.


  METHOD given_no_structure_no_fields.
    DATA(rows) = VALUE ty_segment_rows( ( nr = '0001' segmenttyp = 'Z1NO_STRUCTURE' hlevel = '02' occmax = '1' ) ).
    DATA(double) = function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' ).
    DATA(output) = double->create_output_configuration( )->set_table_parameter( name  = 'PT_SEGMENTS'
                                                                                value = rows ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).

    DATA(syntax) = cut->read_syntax( idoc_type ).

    cl_abap_unit_assert=>assert_initial( act = syntax-fields
                                         msg = `A segment type without DDIC structure must simply have no fields` ).
  ENDMETHOD.


  METHOD given_new_last_segment_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    idoc->add( 'E1EDP01' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A new segment at the end must not be saved either` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '038'
                                            msg = `Wrong error - expected: only contents can be saved` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_other_segments_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    " as many segments as before, but a material less and an item more
    idoc->find_first( 'E1EDP19' )->remove( ).
    idoc->add( 'E1EDP01' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `The same number of segments must not hide other segments` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '038'
                                            msg = `Wrong error - expected: only contents can be saved` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_segment_unknown_raises.
    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'SEGMENT_UNKNOWN' ).

    TRY.
        cut->read_syntax( idoc_type ).
        cl_abap_unit_assert=>fail( msg = `An IDoc type with an unknown segment must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '034'
                                            msg = `Wrong error - expected: a segment does not exist` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_no_relation_raises.
    function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'RELATION_NOT_FOUND' ).

    TRY.
        cut->read_syntax( idoc_type ).
        cl_abap_unit_assert=>fail( msg = `An extension of another basic type must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '033'
                                            msg = `Wrong error - expected: the extension does not belong to the type` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_invalid_number_raises.
    function_modules->get_double( 'IDOC_READ_COMPLETELY' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_NUMBER_INVALID' ).

    TRY.
        cut->load( docnum ).
        cl_abap_unit_assert=>fail( msg = `An invalid IDoc number must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '031'
                                            msg = `Wrong error - expected: invalid number` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_idoc_gone_save_raises.
    DATA(idoc) = loaded_idoc( ).
    function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_NOT_EXIST' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `An IDoc deleted since loading must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '047'
                                            msg = `Wrong error - expected: no longer exists` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_status_fixed_save_raises.
    DATA(idoc) = loaded_idoc( ).
    function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'STATUS_IS_UNABLE_FOR_CHANGING' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `An IDoc in a final status must not be saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '036'
                                            msg = `Wrong error - expected: the status does not allow changes` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_not_open_save_raises.
    DATA(idoc) = loaded_idoc( ).
    function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_NOT_OPEN' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `Any other refusal to open must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '044'
                                            msg = `Wrong error - expected: could not be opened` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_change_refused_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).
    function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DATA_RECORD_NOT_EXIST' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A change SAP refuses must not look saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '049'
                                            msg = `Wrong error - expected: the record is not stored` ).
    ENDTRY.

    verify_close( update = abap_false
                  commit = abap_false ).
  ENDMETHOD.


  METHOD given_change_not_open_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).
    function_modules->get_double( 'EDI_CHANGE_DATA_SEGMENTS' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'IDOC_NOT_OPEN' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A change of an IDoc that is not open must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '037'
                                            msg = `Wrong error - expected: not open for editing` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_db_error_save_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).
    function_modules->get_double( 'EDI_DOCUMENT_CLOSE_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DB_ERROR' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `A failed database update must not look saved` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '041'
                                            msg = `Wrong error - expected: the database update failed` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_close_not_open_raises.
    DATA(idoc) = loaded_idoc( ).
    configure_edit( stored_control( ) ).
    second_item( idoc )->set_value( field = 'MENEE'
                                    value = 'KGM' ).
    function_modules->get_double( 'EDI_DOCUMENT_CLOSE_EDIT' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'IDOC_NOT_OPEN' ).

    TRY.
        cut->save( idoc ).
        cl_abap_unit_assert=>fail( msg = `Closing an IDoc that is not open must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '048'
                                            msg = `Wrong error - expected: not open` ).
    ENDTRY.
  ENDMETHOD.


  METHOD when_status_read_then_fields.
    configure_status( VALUE #( ( status = '51'
                                 logdat = '20261229'
                                 logtim = '233900'
                                 statyp = 'E'
                                 stamqu = 'SAP'
                                 stamid = known_message-id
                                 stamno = known_message-number
                                 stapa1 = '4711'
                                 segnum = '000003'
                                 segfld = 'IDTNR' ) ) ).

    DATA(status_records) = cut->read_status_records( docnum ).

    cl_abap_unit_assert=>assert_equals(
      act = status_records
      exp = VALUE zif_idoctor_repository=>ty_status_records( ( status         = '51'
                                                               logged_on      = '20261229'
                                                               logged_at      = '233900'
                                                               msgty          = 'E'
                                                               msgid          = known_message-id
                                                               msgno          = known_message-number
                                                               text           = message_text( '4711' )
                                                               segment_number = '000003'
                                                               field_name     = 'IDTNR' ) )
      msg = `Every field must come from the status record, the text from the message` ).
  ENDMETHOD.


  METHOD given_two_statuses_then_order.
    configure_status( VALUE #( ( status = '50' statxt = 'IDoc added' )
                               ( status = '51' statxt = 'Application document not posted' ) ) ).

    DATA(status_records) = cut->read_status_records( docnum ).

    cl_abap_unit_assert=>assert_equals(
      act = VALUE string_table( FOR status_record IN status_records ( status_record-text ) )
      exp = VALUE string_table( ( `IDoc added` ) ( `Application document not posted` ) )
      msg = `Status records must come as SAP reads them, oldest first` ).
  ENDMETHOD.


  METHOD given_no_status_then_empty.
    configure_status( VALUE #( ) ).

    cl_abap_unit_assert=>assert_initial( act = cut->read_status_records( docnum )
                                         msg = `An IDoc without status records has none to return` ).
  ENDMETHOD.


  METHOD given_no_idoc_status_raises.
    function_modules->get_double( 'IDOC_READ_COMPLETELY' )->configure_call(
      )->ignore_all_parameters(
      )->then_raise_classic_exception( 'DOCUMENT_NOT_EXIST' ).

    TRY.
        cut->read_status_records( docnum ).
        cl_abap_unit_assert=>fail( msg = `A missing IDoc must raise` ).
      CATCH zcx_idoctor_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno
                                            exp = '030'
                                            msg = `Wrong error - expected: IDoc does not exist` ).
    ENDTRY.
  ENDMETHOD.


  METHOD given_sap_message_then_t100.
    DATA(text) = text_of( VALUE #( stamqu = 'SAP'
                                   stamid = known_message-id
                                   stamno = known_message-number
                                   stapa1 = '4711'
                                   statxt = 'IDoc & fehlt' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = message_text( '4711' )
                                        msg = `A message of this system must come in the logon language` ).
  ENDMETHOD.


  METHOD given_text_only_then_filled.
    DATA(text) = text_of( VALUE #( statxt = 'No authorization (plan version &, type &, object &)'
                                   stapa1 = '01'
                                   stapa2 = 'C'
                                   stapa3 = '22000677' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = `No authorization (plan version 01, type C, object 22000677)`
                                        msg = `The parameters must replace the placeholders one after the other` ).
  ENDMETHOD.


  METHOD given_foreign_id_then_own_text.
    DATA(text) = text_of( VALUE #( stamqu = 'EXT'
                                   stamid = known_message-id
                                   stamno = known_message-number
                                   statxt = 'Partner & unknown'
                                   stapa1 = 'ACME' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = `Partner ACME unknown`
                                        msg = `Only qualifier SAP makes the ID a message class of this system` ).
  ENDMETHOD.


  METHOD given_no_qualifier_then_t100.
    DATA(text) = text_of( VALUE #( stamid = known_message-id
                                   stamno = known_message-number
                                   stapa1 = '4711' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = message_text( '4711' )
                                        msg = `Without a text of its own the record must not end up empty` ).
  ENDMETHOD.


  METHOD given_numbers_in_text_filled.
    DATA(text) = text_of( VALUE #( statxt = 'Item &2 of order &1: &1 is blocked'
                                   stapa1 = '4711'
                                   stapa2 = '10' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = `Item 10 of order 4711: 4711 is blocked`
                                        msg = `Numbered placeholders must get the parameter of their number` ).
  ENDMETHOD.


  METHOD given_ampersand_in_value_kept.
    DATA(text) = text_of( VALUE #( statxt = 'Customer & has no address &'
                                   stapa1 = 'Smith & Sons'
                                   stapa2 = 'WE' ) ).

    cl_abap_unit_assert=>assert_equals( act = text
                                        exp = `Customer Smith & Sons has no address WE`
                                        msg = `An ampersand of a parameter is no placeholder` ).
  ENDMETHOD.


  METHOD loaded_idoc.
    configure_idoc( ).
    configure_syntax( ).
    result = cut->load( docnum ).
  ENDMETHOD.


  METHOD second_item.
    result = idoc->find_first( name  = 'E1EDP01'
                               field = 'POSEX'
                               value = '000020' ).
  ENDMETHOD.


  METHOD configure_idoc.
    DATA(double) = function_modules->get_double( 'IDOC_READ_COMPLETELY' ).
    DATA(output) = double->create_output_configuration(
      )->set_exporting_parameter( name  = 'IDOC_CONTROL'
                                  value = stored_control( )
      )->set_table_parameter( name  = 'INT_EDIDD'
                              value = stored_records( ) ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).
  ENDMETHOD.


  METHOD configure_status.
    DATA(double) = function_modules->get_double( 'IDOC_READ_COMPLETELY' ).
    DATA(output) = double->create_output_configuration(
      )->set_table_parameter( name  = 'INT_EDIDS'
                              value = status_records ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).
  ENDMETHOD.


  METHOD text_of.
    configure_status( VALUE #( ( status_record ) ) ).
    DATA(status_records) = cut->read_status_records( docnum ).
    result = VALUE #( status_records[ 1 ]-text OPTIONAL ).
  ENDMETHOD.


  METHOD message_text.
    MESSAGE ID known_message-id TYPE 'E' NUMBER known_message-number WITH parameter INTO result.
  ENDMETHOD.


  METHOD configure_syntax.
    DATA(double) = function_modules->get_double( 'IDOCTYPE_READ_COMPLETE' ).
    DATA(output) = double->create_output_configuration(
      )->set_table_parameter( name  = 'PT_SEGMENTS'
                              value = segment_rows( ) ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).
  ENDMETHOD.


  METHOD configure_edit.
    DATA(double) = function_modules->get_double( 'EDI_DOCUMENT_OPEN_FOR_EDIT' ).
    DATA(output) = double->create_output_configuration(
      )->set_exporting_parameter( name  = 'IDOC_CONTROL'
                                  value = control
      )->set_table_parameter( name  = 'IDOC_DATA'
                              value = stored_records( ) ).
    double->configure_call( )->ignore_all_parameters( )->then_set_output( output ).
  ENDMETHOD.


  METHOD verify_close.
    DATA(close) = function_modules->get_double( 'EDI_DOCUMENT_CLOSE_EDIT' ).
    DATA(expected_close) = close->create_input_configuration(
      )->set_importing_parameter( name  = 'DOCUMENT_NUMBER'
                                  value = docnum
      )->set_importing_parameter( name  = 'DO_UPDATE'
                                  value = update
      )->set_importing_parameter( name  = 'DO_COMMIT'
                                  value = commit ).
    close->verify( expected_close )->is_called_once( ).
  ENDMETHOD.


  METHOD stored_control.
    result = VALUE #( docnum = docnum
                      idoctp = idoc_type
                      upddat = '20261001'
                      updtim = '120000' ).
  ENDMETHOD.


  METHOD stored_records.
    DATA header TYPE e1edk01.
    DATA first_item TYPE e1edp01.
    DATA material TYPE e1edp19.
    DATA other_item TYPE e1edp01.

    header-curcy = 'EUR'.
    first_item-posex = '000010'.
    first_item-menee = 'PCE'.
    material-qualf = '002'.
    material-idtnr = 'MAT-A'.
    other_item-posex = '000020'.
    other_item-menee = 'PCE'.
    result = VALUE #( docnum = docnum
                      ( segnum = '000001' segnam = 'E1EDK01' hlevel = '02' sdata = header )
                      ( segnum = '000002' segnam = 'E1EDP01' hlevel = '02' sdata = first_item )
                      ( segnum = '000003' segnam = 'E1EDP19' hlevel = '03' sdata = material psgnum = '000002' )
                      ( segnum = '000004' segnam = 'E1EDP01' hlevel = '02' sdata = other_item ) ).
  ENDMETHOD.


  METHOD segment_rows.
    " E1EDP01 starts a group: the segment itself 1..1 per group, the group 1..999999;
    " E1EDP19 is optional although its OCCMIN says 1, as SAP stores it
    result = VALUE #( ( nr = '0001' segmenttyp = 'E1EDK01' hlevel = '02' mustfl = abap_true
                        occmin = '1' occmax = '1' )
                      ( nr = '0002' segmenttyp = 'E1EDP01' hlevel = '02' mustfl = abap_true
                        occmin = '1' occmax = '1' parflg = abap_true
                        grp_mustfl = abap_true grp_occmin = '1' grp_occmax = '999999' )
                      ( nr = '0003' segmenttyp = 'E1EDP19' hlevel = '03' parseg = 'E1EDP01' parpno = '0002'
                        occmin = '1' occmax = '99' ) ).
  ENDMETHOD.

ENDCLASS.
