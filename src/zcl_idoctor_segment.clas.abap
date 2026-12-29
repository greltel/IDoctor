"! A segment of an IDoc - one node of the tree that zcl_idoctor holds. It reads and writes its
"! data as a whole structure or field by field, navigates and searches the segments below it,
"! and hands every structural change (add, insert, remove) to its IDoc, which owns the rules.
CLASS zcl_idoctor_segment DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE
  GLOBAL FRIENDS zcl_idoctor.

  PUBLIC SECTION.
    "! Segments are created by their IDoc only, through its add and insert methods.
    "!
    "! @parameter idoc       | IDoc the segment belongs to
    "! @parameter definition | Definition of the segment type
    "! @parameter parent     | Parent segment; not bound for a top-level segment
    METHODS constructor
      IMPORTING idoc       TYPE REF TO zcl_idoctor
                definition TYPE zcl_idoctor=>ty_segment_definition
                parent     TYPE REF TO zcl_idoctor_segment OPTIONAL.

    "! @parameter result | Segment type, e.g. E1EDP01
    METHODS name
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_segment_type.

    "! @parameter result | IDoc the segment belongs to
    METHODS idoc
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor.

    "! @parameter result | Parent segment; not bound for a top-level segment and after remove( )
    METHODS parent
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment.

    "! Number of the segment - the SEGNUM that to_edidd( ) of its IDoc gives it now. It changes
    "! when segments in front of it are added or removed; find_by_number( ) of the IDoc is the
    "! way back from a number to the segment.
    "!
    "! @parameter result | Segment number, from 000001 in document order
    "! @raising zcx_idoctor_error | The segment was removed
    METHODS number
      RETURNING VALUE(result) TYPE edidd-segnum
      RAISING   zcx_idoctor_error.

    "! Child segments.
    "!
    "! @parameter name   | Only children of this segment type; all children when initial
    "! @parameter result | Children in document order
    METHODS children
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type OPTIONAL
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_segments.

    "! Reads one field of the segment data.
    "!
    "! @parameter field  | Field name, e.g. CURCY
    "! @parameter result | Field content without trailing blanks
    "! @raising zcx_idoctor_error | The field is not defined for the segment type
    METHODS get_value
      IMPORTING field         TYPE zcl_idoctor=>ty_field_name
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_idoctor_error.

    "! Writes one field of the segment data, left-aligned; the rest of the field is cleared.
    "!
    "! @parameter field | Field name, e.g. CURCY
    "! @parameter value | New content; must fit into the field, trailing blanks do not count
    "! @parameter self  | This segment, so that further calls can be chained
    "! @raising zcx_idoctor_error | The field is not defined for the segment type, or the value
    "!                             is longer than the field
    METHODS set_value
      IMPORTING field       TYPE zcl_idoctor=>ty_field_name
                value       TYPE clike
      RETURNING VALUE(self) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! Reads the whole segment data into a structure, e.g. one typed with the DDIC structure of
    "! the segment type (E1EDP01).
    "!
    "! @parameter data | Character-like structure or field of at most 1000 characters; a DDIC
    "!                  structure must be the one of the segment type or of its definition
    "! @raising zcx_idoctor_error | The type of data does not fit the segment
    METHODS get_data
      EXPORTING data TYPE any
      RAISING   zcx_idoctor_error.

    "! Replaces the whole segment data with the content of a structure.
    "!
    "! @parameter data | Character-like structure or field of at most 1000 characters; a DDIC
    "!                  structure must be the one of the segment type or of its definition
    "! @parameter self | This segment, so that further calls can be chained
    "! @raising zcx_idoctor_error | The type of data does not fit the segment
    METHODS set_data
      IMPORTING data        TYPE any
      RETURNING VALUE(self) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! First segment below this one with the given type and, when a field is given, field value.
    "!
    "! @parameter name   | Segment type
    "! @parameter field  | Field to compare; when initial, every segment of the type matches
    "! @parameter value  | Content the field must have; compared without trailing blanks
    "! @parameter result | First match in document order
    "! @raising zcx_idoctor_error | The segment type or field is not defined, or no segment matches
    METHODS find_first
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type
                field         TYPE zcl_idoctor=>ty_field_name OPTIONAL
                value         TYPE clike OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! All segments below this one with the given type and, when a field is given, field value -
    "! without a type, every segment below this one.
    "!
    "! @parameter name   | Segment type; when initial, every segment matches
    "! @parameter field  | Field to compare, only together with a segment type; when initial,
    "!                    every segment of the type matches
    "! @parameter value  | Content the field must have; compared without trailing blanks
    "! @parameter result | Matches in document order; empty when there is none
    "! @raising zcx_idoctor_error | The segment type or field is not defined, or a field is given
    "!                             without a segment type
    METHODS find_all
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type OPTIONAL
                field         TYPE zcl_idoctor=>ty_field_name OPTIONAL
                value         TYPE clike OPTIONAL
      PREFERRED PARAMETER name
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_segments
      RAISING   zcx_idoctor_error.

    "! Adds a child segment where the syntax puts it: after the children of its own type,
    "! before the segment types that follow it in the IDoc type.
    "!
    "! @parameter name   | Segment type of the child
    "! @parameter result | The new, empty segment
    "! @raising zcx_idoctor_error | The type is not defined or is no child type of this segment,
    "!                             it already occurs here as often as allowed, or this segment
    "!                             was removed
    METHODS add
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! Inserts a new sibling directly before this segment.
    "!
    "! @parameter name   | Segment type of the new segment
    "! @parameter result | The new, empty segment
    "! @raising zcx_idoctor_error | The type is not defined or belongs under another parent, it
    "!                             already occurs here as often as allowed, the place breaks the
    "!                             order of the syntax, or this segment was removed
    METHODS insert_before
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! Inserts a new sibling directly after this segment.
    "!
    "! @parameter name   | Segment type of the new segment
    "! @parameter result | The new, empty segment
    "! @raising zcx_idoctor_error | The type is not defined or belongs under another parent, it
    "!                             already occurs here as often as allowed, the place breaks the
    "!                             order of the syntax, or this segment was removed
    METHODS insert_after
      IMPORTING name          TYPE zcl_idoctor=>ty_segment_type
      RETURNING VALUE(result) TYPE REF TO zcl_idoctor_segment
      RAISING   zcx_idoctor_error.

    "! Removes this segment and everything below it from the IDoc. Whether the IDoc still has
    "! every mandatory segment afterwards is reported by validate( ) of the IDoc.
    "!
    "! @raising zcx_idoctor_error | The segment was removed already
    METHODS remove
      RAISING zcx_idoctor_error.

  PRIVATE SECTION.
    DATA root TYPE REF TO zcl_idoctor.
    DATA definition TYPE zcl_idoctor=>ty_segment_definition.
    DATA parent_segment TYPE REF TO zcl_idoctor_segment.
    DATA child_segments TYPE zcl_idoctor=>ty_segments.
    DATA sdata TYPE edidd-sdata.
    " position of the data record the segment was built from; 000000 for an added segment
    DATA original_number TYPE edidd-segnum.
    " data before the first write; not bound until then, so that only written segments pay for it
    DATA original_data TYPE REF TO edidd-sdata.
    " set by the IDoc when the segment is removed - the segments below it go with it
    DATA is_removed TYPE abap_bool.

    " called by zcl_idoctor
    METHODS changes
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_changes ##CALLED.

    METHODS change
      IMPORTING field_name    TYPE zcl_idoctor=>ty_field_name OPTIONAL
                old_value     TYPE csequence
                new_value     TYPE csequence
      RETURNING VALUE(result) TYPE zcl_idoctor=>ty_change.

    METHODS keep_original.

    METHODS collect
      IMPORTING query   TYPE zcl_idoctor=>ty_query
      CHANGING  matches TYPE zcl_idoctor=>ty_segments.
ENDCLASS.



CLASS ZCL_IDOCTOR_SEGMENT IMPLEMENTATION.


  METHOD constructor.
    root = idoc.
    me->definition = definition.
    parent_segment = parent.
  ENDMETHOD.


  METHOD name.
    result = definition-segment_type.
  ENDMETHOD.


  METHOD idoc.
    result = root.
  ENDMETHOD.


  METHOD parent.
    result = parent_segment.
  ENDMETHOD.


  METHOD children.
    result = zcl_idoctor=>of_type( segments = child_segments
                                   name     = name ).
  ENDMETHOD.


  METHOD get_value.
    DATA(field_definition) = root->field_definition( segment_type = definition-segment_type
                                                     field_name   = field ).
    result = sdata+field_definition-offset(field_definition-length).
  ENDMETHOD.


  METHOD set_value.
    DATA(field_definition) = root->field_definition( segment_type = definition-segment_type
                                                     field_name   = field ).
    " a field cannot tell trailing blanks from its padding, so they never count
    DATA(content) = shift_right( val = value
                                 sub = ` ` ).
    IF strlen( content ) > field_definition-length.
      DATA(length_text) = |{ field_definition-length }|.
      RAISE EXCEPTION TYPE zcx_idoctor_error
        MESSAGE e007(zidoctor) WITH content field_definition-field_name length_text.
    ENDIF.
    keep_original( ).
    sdata+field_definition-offset(field_definition-length) = content.
    self = me.
  ENDMETHOD.


  METHOD get_data.
    CLEAR data.
    root->check_data_type( data       = data
                           definition = definition ).
    data = sdata.
  ENDMETHOD.


  METHOD set_data.
    root->check_data_type( data       = data
                           definition = definition ).
    keep_original( ).
    sdata = data.
    self = me.
  ENDMETHOD.


  METHOD find_first.
    result = root->find_first_in( segments = child_segments
                                  query    = root->query_for( name  = name
                                                              field = field
                                                              value = value ) ).
  ENDMETHOD.


  METHOD find_all.
    result = root->find_in( segments = child_segments
                            query    = root->query_for( name  = name
                                                        field = field
                                                        value = value ) ).
  ENDMETHOD.


  METHOD add.
    result = root->add_child( parent = me
                              name   = name ).
  ENDMETHOD.


  METHOD insert_before.
    result = root->insert_next_to( anchor = me
                                   name   = name
                                   after  = abap_false ).
  ENDMETHOD.


  METHOD insert_after.
    result = root->insert_next_to( anchor = me
                                   name   = name
                                   after  = abap_true ).
  ENDMETHOD.


  METHOD remove.
    root->remove_segment( me ).
  ENDMETHOD.


  METHOD keep_original.
    IF original_data IS NOT BOUND.
      original_data = NEW #( sdata ).
    ENDIF.
  ENDMETHOD.


  METHOD changes.
    IF original_data IS NOT BOUND.
      RETURN.
    ENDIF.
    " takes over every field found changed - what still differs at the end belongs to no field
    DATA(explained) = original_data->*.
    DATA(fields) = root->fields_in_order( definition-segment_type ).
    LOOP AT fields INTO DATA(field).
      IF explained+field-offset(field-length) <> sdata+field-offset(field-length).
        INSERT change( field_name = field-field_name
                       old_value  = explained+field-offset(field-length)
                       new_value  = sdata+field-offset(field-length) ) INTO TABLE result.
        explained+field-offset(field-length) = sdata+field-offset(field-length).
      ENDIF.
    ENDLOOP.
    IF explained <> sdata.
      INSERT change( old_value = original_data->*
                     new_value = sdata ) INTO TABLE result.
    ENDIF.
  ENDMETHOD.


  METHOD change.
    result = VALUE #( segment         = me
                      original_number = original_number
                      field_name      = field_name
                      old_value       = old_value
                      new_value       = new_value ).
  ENDMETHOD.


  METHOD collect.
    IF ( query-segment_type IS INITIAL OR definition-segment_type = query-segment_type )
       AND ( query-field IS INITIAL OR sdata+query-field-offset(query-field-length) = query-value ).
      INSERT me INTO TABLE matches.
    ENDIF.
    LOOP AT child_segments INTO DATA(child).
      child->collect( EXPORTING query   = query
                      CHANGING  matches = matches ).
    ENDLOOP.
  ENDMETHOD.


  METHOD number.
    result = root->number_of( me ).
  ENDMETHOD.
ENDCLASS.
