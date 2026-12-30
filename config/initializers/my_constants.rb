  # typed: strict

  # topics
  SPOT_TOPIC=35
  TEST_SPOT_TOPIC=43
  ALERT_TOPIC=1
  TEST_ALERT_TOPIC=44
  HELP_TOPIC=39
  FAQ_TOPIC=40
  NEWS_TOPIC=4
  VK_NEWS_TOPIC=49
  AWARDS_TOPIC=42
  PHOTO_TOPIC=41

  # NZTM valid lat-long ranges
  NZTM_LAT_RANGE = (-47.33..-34.1)
  NZTM_LNG_RANGE = (166.37..178.63)

  # specific posts
  ACCESS_INFO="/posts/831/"
  VK_ACCESS_INFO="/posts/16843/"
  # mutex locks
  SCHED_LOCK = 1

  #notifcation types
  NOTIFICATION_PUSHOVER = 1
  NOTIFICATION_EMAIL = 2

  USER_AGENT_STRING = "ontheair.nz [v3.0] (contact: admin@ontheair.nz)"

  MACHINE_CALLSIGNS = %w[ZLOTA PNP SMS APSPOT SOTAMAT]

  # per scheme regex - should move to db
  SIOTA_REGEX = /^VK-[a-zA-Z]{3}\d{1}/
  POTA_REGEX = /^[a-zA-Z0-9]{1,2}-\d{4,5}/
  WWFF_REGEX = /^\d{0,1}[a-zA-Z]{1,2}[fF]{2}-\d{4}/
  SOTA_REGEX = /\A(?:[0-9][A-Z][0-9]|[A-Z][0-9][A-Z]|[0-9]?[A-Z]{1,3}[0-9]?)\/[A-Z]{2}-(?:00[1-9]|0[1-9][0-9]|[1-9][0-9]{2}|XXX)\z/i
  HEMA_REGEX = /\A(?:[0-9][A-Z][0-9]|[A-Z][0-9][A-Z]|[0-9]?[A-Z]{1,3}[0-9]?)\/H[A-Z]{2}-(?:00[1-9]|0[1-9][0-9]|[1-9][0-9]{2}|XXX)\z/i
  LLOTA_REGEX = /^[lL]{2}^\d{0,1}[a-zA-Z]-\d{4}/
  ILLW_REGEX = /^[A-Z]{2}\d{4}/
  AUSPARKS_REGEX = /AUS-\d{4,5}/
  VALID_CALLSIGN_REGEX = /\A[a-zA-Z0-9]{1,3}\d[a-zA-Z0-9]*[a-zA-Z]+\z/i
  # HAck until we support IOTA
  IOTA_JSON = %q{ [{"Award":"IOTA","Location":"AN-003","Name":"Heard Island","Latitude":"0","Longitude":"0","DXCC":"111"},{"Award":"IOTA","Location":"AN-005","Name":"Macquarie Island","Latitude":"0","Longitude":"0","DXCC":"153"},{"Award":"IOTA","Location":"AN-016","Name":"Antarctica (VK,AX & VI only)","Latitude":"0","Longitude":"0","DXCC":"13"},{"Award":"IOTA","Location":"OC-001","Name":"Australia","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-002","Name":"Christmas Island","Latitude":"0","Longitude":"0","DXCC":"35"},{"Award":"IOTA","Location":"OC-003","Name":"Cocos (Keeling) Islands","Latitude":"0","Longitude":"0","DXCC":"38"},{"Award":"IOTA","Location":"OC-004","Name":"Lord Howe Island","Latitude":"0","Longitude":"0","DXCC":"147"},{"Award":"IOTA","Location":"OC-005","Name":"Norfolk Island","Latitude":"0","Longitude":"0","DXCC":"189"},{"Award":"IOTA","Location":"OC-006","Name":"Tasmania","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-007","Name":"Willis Islands","Latitude":"0","Longitude":"0","DXCC":"303"},{"Award":"IOTA","Location":"OC-071","Name":"Western Australia State (North Coast) West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-072","Name":"Mellish Reef","Latitude":"0","Longitude":"0","DXCC":"171"},{"Award":"IOTA","Location":"OC-136","Name":"Victoria State Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-137","Name":"Queensland State (South Coast) South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-138","Name":"Queensland State (Torres Strait) group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-139","Name":"South Australia State East Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-140","Name":"Western Australia State (N.W. Coast) West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-141","Name":"Northern Territory (Gulf of Carpentaria) North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-142","Name":"Queensland State (South Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-154","Name":"Western Australia State (North Coast) East group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-160","Name":"Queensland State (South Coast) North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-164","Name":"Western Australia State (S.W. Coast) South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-170","Name":"Western Australia State (South Coast) East Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-171","Name":"Queensland State (North Coast) South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-172","Name":"Queensland State (North Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-173","Name":"Northern Territory (Arafura Sea Coast) West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-183","Name":"Western Australia State (S.W. Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-185","Name":"Northern Territory (Arafura Sea Coast) East group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-187","Name":"Queensland State (North Coast) North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-193","Name":"Western Australia State (South Coast) West Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-194","Name":"New South Wales State North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-195","Name":"Furneaux group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-196","Name":"Victoria State East group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-198","Name":"Northern Territory (Gulf of Carpentaria) South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-199","Name":"Western Australia State (N.W. Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-206","Name":"Western Australia State (S.W. Coast) North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-211","Name":"Houtman Abrolhos","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-212","Name":"New South Wales State Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-214","Name":"Western Australia State (N.W. Coast) East group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-216","Name":"Ashmore and Cartier Islands","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-220","Name":"South Australia State West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-223","Name":"New South Wales State South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-227","Name":"Queensland State (Gulf of Carpentaria) South group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-228","Name":"South Australia State East group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-229","Name":"Northern Territory (Arafura Sea Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-230","Name":"Rowley Shoals","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-233","Name":"Tasmania\"s Coastal Islands","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-234","Name":"Browse Island","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-243","Name":"Western Australia State (South Coast) West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-251","Name":"Victoria State West group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-255","Name":"Queensland State (Gulf of Carpentaria) North group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-261","Name":"South Australia State West Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-265","Name":"Coral Sea Islands Territory South","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-266","Name":"Western Australia State (North Coast) Centre group","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-267","Name":"Coral Sea Islands Territory North","Latitude":"0","Longitude":"0","DXCC":"150"},{"Award":"IOTA","Location":"OC-294","Name":"Sandy Island","Latitude":"0","Longitude":"0","DXCC":"150"}]}
