import { pool } from "../db/pool";

export interface MatchedPartner {
  partnerId: string;
  partnerName: string;
  controlRoomPhoneE164: string;
  zoneName: string;
  priorityRank: number;
}

export async function findCoveringPartner(
  lat: number,
  lng: number
): Promise<MatchedPartner | null> {
  const { rows } = await pool.query<MatchedPartner>(
    `
    SELECT
      rp.id AS "partnerId",
      rp.name AS "partnerName",
      rp.control_room_phone_e164 AS "controlRoomPhoneE164",
      pcz.zone_name AS "zoneName",
      pcz.priority_rank AS "priorityRank"
    FROM partner_coverage_zones pcz
    JOIN response_partners rp ON rp.id = pcz.partner_id
    WHERE rp.status = 'ACTIVE'
      AND ST_Covers(
        pcz.boundary,
        ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography
      )
    ORDER BY pcz.priority_rank ASC
    LIMIT 1
    `,
    [lng, lat]
  );

  return rows[0] ?? null;
}