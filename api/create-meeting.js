// api/create-meeting.js

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method Not Allowed' });
  }

  // You might want to pass an appointment ID to link the meeting
  const { appointmentId } = req.body;

  try {
    const response = await fetch("https://api.whereby.dev/v1/meetings", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${process.env.WHEREBY_API_KEY}`
      },
      body: JSON.stringify({
        // The meeting will be deleted one hour after this time
        endDate: new Date(Date.now() + 60 * 60 * 1000).toISOString(),
        fields: ["hostRoomUrl"], // Request the host URL
      }),
    });

    if (!response.ok) {
      throw new Error(`Whereby API error: ${response.statusText}`);
    }

    const meetingData = await response.json();
    const { roomUrl } = meetingData;

    // TODO: Save the `roomUrl` to your Supabase `appointments` table
    // using the appointmentId.

    res.status(200).json({ meetingUrl: roomUrl });

  } catch (error) {
    console.error("Error creating Whereby meeting:", error);
    res.status(500).json({ error: 'Failed to create video meeting.' });
  }
}