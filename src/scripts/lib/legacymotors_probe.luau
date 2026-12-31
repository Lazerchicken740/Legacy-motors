-- Legacy Motors (from Sahara Flex): what a straight line through the world meets first. Calls natives: use
-- it from the tick.

local NOTHING = string.rep("\0", 16)

-- From one point to another, through `ignore` (an entity). Returns where it hit and
-- the entity that was hit, or nil when the way is clear.
return function(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, ignore: string?): (number?, number, number, string?)
    local ok, test = pcall(vise.native.call, "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32", x1, y1, z1, x2, y2, z2, -1, ignore or NOTHING, 4)
    if not ok or type(test) ~= "number" or test == 0 then
        return nil, 0, 0, nil
    end
    local hit, position, entity = buffer.create(16), buffer.create(16), buffer.create(16)
    local ready, status = pcall(vise.native.call, "SHAPETEST::GET_SHAPE_TEST_RESULT",
        "i32,buf,buf,buf,buf,b->i32", test, hit, position, buffer.create(16), entity, false)
    if not ready or status ~= 2 or buffer.readi32(hit, 0) == 0 then
        return nil, 0, 0, nil
    end
    local handle = buffer.readstring(entity, 0, 16)
    return buffer.readf32(position, 0), buffer.readf32(position, 4), buffer.readf32(position, 8),
        if handle ~= NOTHING then handle else nil
end
