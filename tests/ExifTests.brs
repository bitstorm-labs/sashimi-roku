' Off-device tests for source/utils/Exif.bs: a JPEG's EXIF orientation read
' from its first bytes, and the rotation that draws it upright. The headers
' are built by hand: SOI, a JFIF APP0, then an APP1 Exif block whose first
' IFD carries a Make tag and (usually) the Orientation tag.

sub main()
    t = { passed: 0, failed: 0 }

    testOrientation(t)
    testDamaged(t)
    testRotation(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

sub add(a as object, bytes as object)
    for each v in bytes
        a.push(v)
    end for
end sub

' A JPEG head with an Exif APP1. orientation < 0 leaves the tag out.
function jpeg(orientation as integer, littleEndian as boolean) as object
    tiff = []
    if littleEndian
        add(tiff, [&h49, &h49, &h2A, 0, 8, 0, 0, 0])
        add(tiff, [2, 0])
        add(tiff, [&h0F, &h01, 2, 0, 4, 0, 0, 0, &h41, &h42, &h43, 0])
        if orientation >= 0
            add(tiff, [&h12, &h01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0])
        else
            add(tiff, [&h10, &h01, 2, 0, 4, 0, 0, 0, &h41, &h42, &h43, 0])
        end if
    else
        add(tiff, [&h4D, &h4D, 0, &h2A, 0, 0, 0, 8])
        add(tiff, [0, 2])
        add(tiff, [&h01, &h0F, 0, 2, 0, 0, 0, 4, &h41, &h42, &h43, 0])
        if orientation >= 0
            add(tiff, [&h01, &h12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0])
        else
            add(tiff, [&h01, &h10, 0, 2, 0, 0, 0, 4, &h41, &h42, &h43, 0])
        end if
    end if
    add(tiff, [0, 0, 0, 0])

    b = [&hFF, &hD8]
    add(b, [&hFF, &hE0, 0, 16, &h4A, &h46, &h49, &h46, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0])
    segLen = 2 + 6 + tiff.count()
    add(b, [&hFF, &hE1, Int(segLen / 256), segLen MOD 256, &h45, &h78, &h69, &h66, 0, 0])
    add(b, tiff)
    add(b, [&hFF, &hDB, 0, 4, 0, 0])
    return b
end function

sub testOrientation(t as object)
    eq(t, "phone photo on its side (8)", Exif_orientation(jpeg(8, true)), 8)
    eq(t, "the other side (6)", Exif_orientation(jpeg(6, true)), 6)
    eq(t, "upside down (3)", Exif_orientation(jpeg(3, true)), 3)
    eq(t, "upright (1)", Exif_orientation(jpeg(1, true)), 1)
    eq(t, "big-endian (Motorola) block", Exif_orientation(jpeg(6, false)), 6)
    eq(t, "no orientation tag", Exif_orientation(jpeg(-1, true)), 1)
    eq(t, "out-of-range value", Exif_orientation(jpeg(9, true)), 1)
    jfifOnly = [&hFF, &hD8, &hFF, &hE0, 0, 16, &h4A, &h46, &h49, &h46, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0, &hFF, &hDA, 0, 2]
    eq(t, "no Exif block", Exif_orientation(jfifOnly), 1)
    ba = CreateObject("roByteArray")
    for each v in jpeg(8, true)
        ba.push(v)
    end for
    eq(t, "from a roByteArray", Exif_orientation(ba), 8)
end sub

sub testDamaged(t as object)
    eq(t, "nothing", Exif_orientation(invalid), 1)
    eq(t, "empty", Exif_orientation([]), 1)
    eq(t, "not a JPEG (PNG)", Exif_orientation([&h89, &h50, &h4E, &h47, &h0D, &h0A, &h1A, &h0A]), 1)
    full = jpeg(8, true)
    ' Cut inside the orientation entry: the bytes that are there are read,
    ' nothing past them.
    cut = []
    for i = 0 to full.count() - 12
        cut.push(full[i])
    end for
    eq(t, "cut inside the IFD", Exif_orientation(cut), 1)
    bad = jpeg(8, true)
    bad[26] = &h58   ' "Exif" -> "ExXf"
    eq(t, "APP1 that is not Exif (XMP)", Exif_orientation(bad), 1)
    bad = jpeg(8, true)
    bad[30] = &h41   ' byte order "II" -> "AI"
    eq(t, "unknown byte order", Exif_orientation(bad), 1)
    bad = jpeg(8, true)
    bad[34] = &hF0   ' IFD offset far past the block
    eq(t, "IFD offset past the block", Exif_orientation(bad), 1)
end sub

sub testRotation(t as object)
    eq(t, "upright stays", Exif_rotation(1), 0.0)
    eq(t, "8 turns a quarter counter-clockwise", Exif_rotation(8), 1.5707964)
    eq(t, "6 turns a quarter clockwise", Exif_rotation(6), -1.5707964)
    eq(t, "3 turns half way", Exif_rotation(3), 3.1415927)
    eq(t, "mirrored 5 (transpose) turns as 6", Exif_rotation(5), -1.5707964)
    eq(t, "mirrored 7 (transverse) turns as 8", Exif_rotation(7), 1.5707964)
    eq(t, "mirrored 2 stays", Exif_rotation(2), 0.0)
    eq(t, "unknown stays", Exif_rotation(0), 0.0)
end sub
