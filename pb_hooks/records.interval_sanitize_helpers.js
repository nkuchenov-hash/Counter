/// <reference path="../pb_data/types.d.ts" />
// Validate supplied fields only. Never read or edit another record.
function validateStartEndOrder(rec) {
    const start = rec.getString("start_time");
    const end = rec.getString("end_time");
    if (start && end && end < start) {
        throw new BadRequestError("end_time must be >= start_time");
    }
}
module.exports = {validateStartEndOrder};
