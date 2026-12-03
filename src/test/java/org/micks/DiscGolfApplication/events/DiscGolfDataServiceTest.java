package org.micks.DiscGolfApplication.events;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.io.ByteArrayInputStream;
import java.sql.Date;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

class DiscGolfDataServiceTest {

    private final DiscGolfEventService eventService = mock(DiscGolfEventService.class);
    private final DiscGolfDataService dataService = new DiscGolfDataService(eventService);

    private static DiscGolfEventDTO event(String title, Integer capacity) {
        return new DiscGolfEventDTO("1", Date.valueOf("2027-05-01"), null, null, null, "", title, "", "", "", capacity, null, "", "");
    }

    @Test
    void exportAndImportKeepEmptyAndSetCapacity() {
        when(eventService.getEvents(null, null)).thenReturn(List.of(event("No limit", null), event("Limited", 72)));
        when(eventService.eventExistsByTitle(anyString())).thenReturn(false);

        byte[] excel = dataService.generateEventsExcel();
        dataService.importEventsExcel(new ByteArrayInputStream(excel));

        ArgumentCaptor<DiscGolfEventDTO> imported = ArgumentCaptor.forClass(DiscGolfEventDTO.class);
        verify(eventService, times(2)).createEvent(imported.capture());
        assertNull(imported.getAllValues().get(0).getCapacity());
        assertEquals(72, imported.getAllValues().get(1).getCapacity());
    }
}
